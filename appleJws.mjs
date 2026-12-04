import 'reflect-metadata';
import * as jose from 'jose';
import {
  BasicConstraintsExtension,
  KeyUsageFlags,
  KeyUsagesExtension,
  X509Certificate,
} from '@peculiar/x509';

/**
 * Apple Root CA - G3 の SHA-256 フィンガープリント。
 * App Store の署名付きデータ (JWS) は必ず Apple Root CA - G3 を頂点とする
 * 証明書チェーン(x5c)で署名されている。
 * https://www.apple.com/certificateauthority/AppleRootCA-G3.cer
 */
export const APPLE_ROOT_CA_G3_SHA256 =
  "63343abfb89a6a03ebb57e9b3f5fa7be7c4f5c756f3017b3a8c488c3653e9179";

export const APPLE_WWDR_INTERMEDIATE_OID = "1.2.840.113635.100.6.2.1";
export const APPLE_APP_STORE_JWS_LEAF_OID = "1.2.840.113635.100.6.11.1";

function base64ToBytes(b64) {
  const bin = atob(b64);
  const bytes = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
  return bytes;
}

function base64UrlDecodeToString(str) {
  let b64 = str.replace(/-/g, '+').replace(/_/g, '/');
  while (b64.length % 4) b64 += '=';
  return new TextDecoder().decode(base64ToBytes(b64));
}

async function sha256Hex(bytes) {
  const digest = await crypto.subtle.digest('SHA-256', bytes);
  return Array.from(new Uint8Array(digest))
    .map((b) => b.toString(16).padStart(2, '0'))
    .join('');
}

/**
 * App Store が発行した JWS (署名付きトランザクション / 通知ペイロード) を検証し、
 * ペイロードを返す。検証に失敗した場合は例外を投げる。
 *
 * 検証内容:
 *  1. alg が ES256 であること
 *  2. x5c チェーンの最後の証明書が Apple Root CA - G3 であること (フィンガープリント固定)
 *  3. チェーン内の各証明書が、1つ上位の証明書で署名されていること
 *  4. 中間・ルート証明書が有効期間内であること
 *  5. リーフ証明書の公開鍵で JWS の署名が正しいこと
 *
 * ※ リーフ証明書の有効期限は検証しない。過去に署名されたトランザクションを
 *    後から再提出するケース(アプリ再起動時の再同期等)があるため。
 *
 * @param {string} jws
 * @param {{ rootSha256?: string, now?: Date }} [opts] テスト用の上書き
 */
export async function verifyAppleJWS(jws, opts = {}) {
  const rootSha256 = (opts.rootSha256 || APPLE_ROOT_CA_G3_SHA256).toLowerCase();
  const requireAppleOids = opts.requireAppleOids ?? !opts.rootSha256;
  const now = opts.now || new Date();

  if (typeof jws !== 'string') throw new Error('Invalid JWS');
  const parts = jws.split('.');
  if (parts.length !== 3) throw new Error('Invalid JWS');

  const header = JSON.parse(base64UrlDecodeToString(parts[0]));
  if (header.alg !== 'ES256') throw new Error('Unsupported alg');
  if (!Array.isArray(header.x5c) || header.x5c.length < 3) {
    throw new Error('Invalid x5c chain');
  }

  // 2. ルート証明書のフィンガープリント固定
  const rootB64 = header.x5c[header.x5c.length - 1];
  const rootFp = await sha256Hex(base64ToBytes(rootB64));
  if (rootFp !== rootSha256) throw new Error('Untrusted root certificate');

  // 3, 4. チェーン検証 (署名・発行者一致・有効期限・CA制約・KeyUsage・Apple拡張OID)
  const certs = header.x5c.map((c) => new X509Certificate(c));

  const leafBc = certs[0].getExtension(BasicConstraintsExtension);
  if (leafBc && leafBc.ca) {
    throw new Error('Leaf certificate must not be a CA');
  }
  const leafKu = certs[0].getExtension(KeyUsagesExtension);
  if (leafKu && (leafKu.usages & KeyUsageFlags.keyCertSign) !== 0) {
    throw new Error('Leaf certificate must not allow keyCertSign');
  }
  if (requireAppleOids && !certs[0].getExtension(APPLE_APP_STORE_JWS_LEAF_OID)) {
    throw new Error('Missing Apple App Store JWS leaf OID');
  }

  let hasWwdrOid = false;
  for (let i = 1; i < certs.length - 1; i++) {
    const bc = certs[i].getExtension(BasicConstraintsExtension);
    if (!bc || !bc.ca) {
      throw new Error('Intermediate certificate lacks CA basic constraints');
    }
    if (typeof bc.pathLength === 'number') {
      const subordinateCaCount = i - 1;
      if (subordinateCaCount > bc.pathLength) {
        throw new Error('Intermediate certificate pathLength exceeded');
      }
    }
    const ku = certs[i].getExtension(KeyUsagesExtension);
    if (ku && (ku.usages & KeyUsageFlags.keyCertSign) === 0) {
      throw new Error('Intermediate certificate lacks keyCertSign usage');
    }
    if (requireAppleOids && !ku) {
      throw new Error('Intermediate certificate lacks KeyUsage extension');
    }
    if (certs[i].getExtension(APPLE_WWDR_INTERMEDIATE_OID)) {
      hasWwdrOid = true;
    }
  }
  if (requireAppleOids && !hasWwdrOid) {
    throw new Error('Missing Apple WWDR intermediate OID');
  }

  const rootBc = certs[certs.length - 1].getExtension(BasicConstraintsExtension);
  if (rootBc && !rootBc.ca) {
    throw new Error('Root certificate lacks CA basic constraints');
  }

  for (let i = 0; i < certs.length - 1; i++) {
    if (certs[i].issuer !== certs[i + 1].subject) {
      throw new Error('Certificate issuer mismatch');
    }
    const ok = await certs[i].verify({
      publicKey: certs[i + 1].publicKey,
      signatureOnly: true,
    });
    if (!ok) throw new Error('Certificate chain signature mismatch');
  }
  for (let i = 1; i < certs.length; i++) {
    if (now < certs[i].notBefore || now > certs[i].notAfter) {
      throw new Error('Certificate expired');
    }
  }

  // 5. JWS 署名の検証 (リーフ証明書の公開鍵)
  const pem = `-----BEGIN CERTIFICATE-----\n${header.x5c[0].match(/.{1,64}/g).join('\n')}\n-----END CERTIFICATE-----`;
  const publicKey = await jose.importX509(pem, 'ES256');
  const { payload } = await jose.compactVerify(jws, publicKey);
  return JSON.parse(new TextDecoder().decode(payload));
}
