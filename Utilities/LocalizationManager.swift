import Foundation
import SwiftUI

enum AppLanguage: String, Codable, CaseIterable {
    case japanese = "日本語"
    case english = "English"
    case german = "Deutsch"
    case french = "Français"
    case spanish = "Español"
    case italian = "Italiano"
    case chineseSimplified = "简体中文"
    case korean = "한국어"
    
    var identifier: String {
        switch self {
        case .japanese: return "ja"
        case .english: return "en"
        case .german: return "de"
        case .french: return "fr"
        case .spanish: return "es"
        case .italian: return "it"
        case .chineseSimplified: return "zh-Hans"
        case .korean: return "ko"
        }
    }

    var webLangPrefix: String {
        switch self {
        case .japanese: return ""
        case .english: return "en/"
        case .german: return "de/"
        case .french: return "fr/"
        case .spanish: return "es/"
        case .italian: return "it/"
        case .chineseSimplified: return "zh/"
        case .korean: return "ko/"
        }
    }

    var webTermsURL: URL {
        URL(string: "https://rowpilot.jp/\(webLangPrefix)terms/")!
    }

    var webPrivacyPolicyURL: URL {
        URL(string: "https://rowpilot.jp/\(webLangPrefix)privacy-policy/")!
    }
}

class LocalizationManager: ObservableObject {
    static let shared = LocalizationManager()
    
    @Published var language: AppLanguage = .japanese
    
    private var translations: [String: [AppLanguage: String]] = [
        // Navigation / Tabs
        "Home": [.japanese: "ホーム", .english: "Home", .german: "Start", .french: "Accueil", .spanish: "Inicio", .italian: "Home", .chineseSimplified: "主页", .korean: "홈"],
        "Tide": [.japanese: "潮位", .english: "Tide", .german: "Gezeiten", .french: "Marée", .spanish: "Marea", .italian: "Marea", .chineseSimplified: "潮汐", .korean: "조류"],
        "Rowing": [.japanese: "乗艇", .english: "Rowing", .german: "Rudern", .french: "Aviron", .spanish: "Remo", .italian: "Canottaggio", .chineseSimplified: "划船", .korean: "조정"],
        "Practice": [.japanese: "練習", .english: "Practice", .german: "Training", .french: "Entraîn.", .spanish: "Práctica", .italian: "Allenamento", .chineseSimplified: "训练", .korean: "연습"],
        "Settings": [.japanese: "設定", .english: "Settings", .german: "Einstellungen", .french: "Réglages", .spanish: "Ajustes", .italian: "Impostazioni", .chineseSimplified: "设置", .korean: "설정"],
        
        // Home View
        "Good Morning": [.japanese: "おはようございます", .english: "Good Morning", .german: "Guten Morgen", .french: "Bonjour", .spanish: "Buenos días", .italian: "Buongiorno", .chineseSimplified: "早上好", .korean: "좋은 아침입니다"],
        "Good Afternoon": [.japanese: "こんにちは", .english: "Good Afternoon", .german: "Guten Tag", .french: "Bon après-midi", .spanish: "Buenas tardes", .italian: "Buon pomeriggio", .chineseSimplified: "下午好", .korean: "안녕하세요"],
        "Good Evening": [.japanese: "こんばんは", .english: "Good Evening", .german: "Guten Abend", .french: "Bonsoir", .spanish: "Buenas noches", .italian: "Buonasera", .chineseSimplified: "晚上好", .korean: "좋은 저녁입니다"],
        "Start Rowing": [.japanese: "スタート", .english: "Start Rowing", .german: "Start", .french: "Commencer", .spanish: "Iniciar", .italian: "Inizia", .chineseSimplified: "开始划船", .korean: "조정 시작"],
        "Plan your session": [.japanese: "練習計画を立てる", .english: "Plan your session", .german: "Einheit planen", .french: "Planifier", .spanish: "Planificar", .italian: "Pianifica", .chineseSimplified: "计划训练", .korean: "훈련 계획"],
        
        // Tide View
        "Tide Graph": [.japanese: "潮位グラフ", .english: "Tide Graph", .german: "Gezeitengraph", .french: "Graphique marée", .spanish: "Gráfico marea", .italian: "Grafico marea", .chineseSimplified: "潮汐图", .korean: "조류 그래프"],
        "High": [.japanese: "満潮", .english: "High", .german: "Flut", .french: "Pleine mer", .spanish: "Pleamar", .italian: "Alta marea", .chineseSimplified: "满潮", .korean: "만조"],
        "Low": [.japanese: "干潮", .english: "Low", .german: "Ebbe", .french: "Basse mer", .spanish: "Bajamar", .italian: "Bassa marea", .chineseSimplified: "干潮", .korean: "간조"],
        "Loading Tide Data...": [.japanese: "潮位データを読み込み中...", .english: "Loading Tide Data...", .german: "Gezeitendaten laden...", .french: "Chargement marée...", .spanish: "Cargando marea...", .italian: "Caricamento marea...", .chineseSimplified: "加载潮汐数据...", .korean: "조류 데이터 로드 중..."],
        "Location permission is disabled.": [.japanese: "位置情報の利用が許可されていません", .english: "Location permission is disabled.", .german: "Standortzugriff deaktiviert.", .french: "Localisation désactivée.", .spanish: "Ubicación desactivada.", .italian: "Posizione disabilitata.", .chineseSimplified: "位置权限已禁用。", .korean: "위치 권한이 비활성화되었습니다."],
        "Select from Map": [.japanese: "地図から観測所を選択", .english: "Select from Map", .german: "Karte öffnen", .french: "Sélectionner carte", .spanish: "Seleccionar mapa", .italian: "Seleziona mappa", .chineseSimplified: "从地图选择", .korean: "지도에서 선택"],
        "Acquiring Location...": [.japanese: "現在地を取得中...", .english: "Acquiring Location...", .german: "Position ermitteln...", .french: "Localisation...", .spanish: "Obteniendo ubicación...", .italian: "Posizione in corso...", .chineseSimplified: "获取位置...", .korean: "위치 취득 중..."],
        
        // MARK: - Settings View
        "Language": [.japanese: "言語", .english: "Language", .german: "Sprache", .french: "Langue", .spanish: "Idioma", .italian: "Lingua", .chineseSimplified: "语言", .korean: "언어"],
        "Theme": [.japanese: "テーマ設定", .english: "Theme", .german: "Design", .french: "Thème", .spanish: "Tema", .italian: "Tema", .chineseSimplified: "主题", .korean: "테마"],
        "Voice Feedback": [.japanese: "音声フィードバック", .english: "Voice Feedback", .german: "Sprachrückmeldung", .french: "Retour vocal", .spanish: "Retroalimentación de voz", .italian: "Feedback vocale", .chineseSimplified: "语音反馈", .korean: "음성 피드백"],
        "Sound Settings": [.japanese: "サウンド設定", .english: "Sound Settings", .german: "Klang", .french: "Son", .spanish: "Sonido", .italian: "Audio", .chineseSimplified: "声音设置", .korean: "사운드 설정"],
        "Sound Effects": [.japanese: "効果音", .english: "Sound Effects", .german: "Soundeffekte", .french: "Effets sonores", .spanish: "Efectos de sonido", .italian: "Effetti sonori", .chineseSimplified: "音效", .korean: "효과음"],
        "Voice Guide": [.japanese: "音声ガイド", .english: "Voice Guide", .german: "Sprachführer", .french: "Guide vocal", .spanish: "Guía de voz", .italian: "Guida vocale", .chineseSimplified: "语音引导", .korean: "음성 가이드"],
        "Display": [.japanese: "表示設定", .english: "Display", .german: "Anzeige", .french: "Affichage", .spanish: "Pantalla", .italian: "Schermo", .chineseSimplified: "显示", .korean: "표시"],
        "Show Battery": [.japanese: "バッテリー状態を表示", .english: "Show Battery", .german: "Akku anzeigen", .french: "Afficher batterie", .spanish: "Mostrar batería", .italian: "Mostra batteria", .chineseSimplified: "显示电池", .korean: "배터리 표시"],
        "Show Battery in Portrait": [.japanese: "縦画面でバッテリーを表示", .english: "Show Battery in Portrait", .german: "Akku im Hochformat anzeigen", .french: "Afficher batterie en portrait", .spanish: "Mostrar batería en vertical", .italian: "Mostra batteria in verticale", .chineseSimplified: "竖屏显示电池", .korean: "세로 화면 배터리 표시"],
        "Show GPS Accuracy": [.japanese: "GPS精度を表示", .english: "Show GPS Accuracy", .german: "GPS-Genauigkeit", .french: "Précision GPS", .spanish: "Precisión GPS", .italian: "Precisione GPS", .chineseSimplified: "显示GPS精度", .korean: "GPS 정확도 표시"],
        "Show Help Buttons": [.japanese: "ヘルプボタンを表示", .english: "Show Help Buttons", .german: "Hilfetasten zeigen", .french: "Boutons d'aide", .spanish: "Botones de ayuda", .italian: "Pulsanti aiuto", .chineseSimplified: "显示帮助按钮", .korean: "도움말 버튼 표시"],
        "Weather Display": [.japanese: "天気予報を表示", .english: "Weather Display", .german: "Wetteranzeige", .french: "Météo", .spanish: "Clima", .italian: "Meteo", .chineseSimplified: "天气显示", .korean: "날씨 표시"],
        "非表示": [.japanese: "非表示", .english: "Hidden", .german: "Ausgeblendet", .french: "Masqué", .spanish: "Oculto", .italian: "Nascosto", .chineseSimplified: "隐藏", .korean: "숨김"],
        "アイコンのみ": [.japanese: "アイコンのみ", .english: "Icon Only", .german: "Nur Symbol", .french: "Icône seule", .spanish: "Solo icono", .italian: "Solo icona", .chineseSimplified: "仅图标", .korean: "아이콘만"],
        "アイコン + 気温": [.japanese: "アイコン + 気温", .english: "Icon & Temp", .german: "Symbol & Temp", .french: "Icône & Temp", .spanish: "Icono & Temp", .italian: "Icona & Temp", .chineseSimplified: "图标+温度", .korean: "아이콘+기온"],
        "アイコン + 気温 + 降水確率": [.japanese: "アイコン + 気温 + 降水確率", .english: "Icon, Temp & Rain %", .german: "Symbol, Temp & Regen", .french: "Icône, Temp & Pluie", .spanish: "Icono, Temp y Lluvia", .italian: "Icona, Temp e Pioggia", .chineseSimplified: "图标+温度+降水", .korean: "아이콘+기온+강수"],
        "フル表示": [.japanese: "フル表示", .english: "Full Display", .german: "Vollständig", .french: "Complet", .spanish: "Completo", .italian: "Completo", .chineseSimplified: "完整显示", .korean: "전체 표시"],
        "Measurement": [.japanese: "計測設定", .english: "Measurement", .german: "Messung", .french: "Mesure", .spanish: "Medición", .italian: "Misurazione", .chineseSimplified: "测量", .korean: "측정"],
        "Auto Start": [.japanese: "動作検出で自動開始", .english: "Auto Start", .german: "Auto-Start", .french: "Démarrage auto", .spanish: "Inicio automático", .italian: "Avvio automatico", .chineseSimplified: "自动开始", .korean: "자동 시작"],
        "Units": [.japanese: "単位", .english: "Units", .german: "Einheiten", .french: "Unités", .spanish: "Unidades", .italian: "Unità", .chineseSimplified: "单位", .korean: "단위"],
        "Distance": [.japanese: "距離", .english: "Distance", .german: "Distanz", .french: "Distance", .spanish: "Distancia", .italian: "Distanza", .chineseSimplified: "距离", .korean: "거리"],
        "Speed": [.japanese: "速度", .english: "Speed", .german: "Geschwindigkeit", .french: "Vitesse", .spanish: "Velocidad", .italian: "Velocità", .chineseSimplified: "速度", .korean: "속도"],
        "Data Sync": [.japanese: "データ同期", .english: "Data Sync", .german: "Datensync", .french: "Sync. données", .spanish: "Sincronización", .italian: "Sincronizzazione", .chineseSimplified: "数据同步", .korean: "데이터 동기화"],
        "Coming Soon": [.japanese: "今後のアップデートで対応予定です", .english: "Coming soon in future updates", .german: "Demnächst verfügbar", .french: "Bientôt disponible", .spanish: "Próximamente", .italian: "Prossimamente", .chineseSimplified: "即将推出", .korean: "곧 제공 예정"],
        "記録を自動でiCloudに同期": [.japanese: "記録を自動でiCloudに同期", .english: "Automatically sync records to iCloud", .german: "Auto-Sync mit iCloud", .french: "Sync auto iCloud", .spanish: "Sincronizar con iCloud", .italian: "Sincronizza con iCloud", .chineseSimplified: "自动同步到iCloud", .korean: "iCloud 자동 동기화"],
        "iCloud Sync Notice": [.japanese: "※設定の変更はアプリの次回起動時に反映されます。", .english: "*Changes will take effect on next launch.", .german: "*Änderungen beim nächsten Start.", .french: "*Modifications au prochain démarrage.", .spanish: "*Cambios al próximo inicio.", .italian: "*Modifiche al prossimo avvio.", .chineseSimplified: "*更改将在下次启动时生效。", .korean: "*변경 사항은 다음 실행 시 적용됩니다."],
        "iCloudバックアップ": [.japanese: "iCloudバックアップ", .english: "iCloud Backup", .german: "iCloud-Backup", .french: "Sauvegarde iCloud", .spanish: "Copia de seguridad iCloud", .italian: "Backup iCloud", .chineseSimplified: "iCloud备份", .korean: "iCloud 백업"],
        "Reset Settings": [.japanese: "設定をリセット", .english: "Reset Settings", .german: "Zurücksetzen", .french: "Réinitialiser", .spanish: "Restablecer", .italian: "Ripristina", .chineseSimplified: "重置设置", .korean: "설정 초기화"],
        "Practice Help": [.japanese: "練習画面のヘルプ", .english: "Practice Help", .german: "Training-Hilfe", .french: "Aide entraîn.", .spanish: "Ayuda práctica", .italian: "Aiuto allenamento", .chineseSimplified: "训练帮助", .korean: "연습 도움말"],
        "Tide Help": [.japanese: "潮位画面のヘルプ", .english: "Tide Help", .german: "Gezeiten-Hilfe", .french: "Aide marée", .spanish: "Ayuda marea", .italian: "Aiuto marea", .chineseSimplified: "潮汐帮助", .korean: "조류 도움말"],
        "RowMode Help": [.japanese: "乗艇画面のヘルプ", .english: "RowMode Help", .german: "RowMode-Hilfe", .french: "Aide RowMode", .spanish: "Ayuda RowMode", .italian: "Aiuto RowMode", .chineseSimplified: "划桨模式帮助", .korean: "조정 모드 도움말"],
        "Reset Alert Message": [.japanese: "すべての設定をデフォルト値に戻します。この操作は取り消せません。", .english: "Reset all settings to default. This cannot be undone.", .german: "Alle Einstellungen zurücksetzen. Nicht rückgängig machbar.", .french: "Réinitialiser tous les réglages. Irréversible.", .spanish: "Restablecer todos los ajustes. No se puede deshacer.", .italian: "Ripristina tutte le impostazioni. Irreversibile.", .chineseSimplified: "将所有设置重置为默认值。此操作不可撤销。", .korean: "모든 설정을 기본값으로 재설정합니다. 취소할 수 없습니다."],
        "Cancel": [.japanese: "キャンセル", .english: "Cancel", .german: "Abbrechen", .french: "Annuler", .spanish: "Cancelar", .italian: "Annulla", .chineseSimplified: "取消", .korean: "취소"],
        "Reset": [.japanese: "リセット", .english: "Reset", .german: "Zurücksetzen", .french: "Réinitialiser", .spanish: "Restablecer", .italian: "Ripristina", .chineseSimplified: "重置", .korean: "초기화"],
        "Terms of Service": [.japanese: "利用規約", .english: "Terms of Service", .german: "Nutzungsbedingungen", .french: "Conditions d'utilisation", .spanish: "Términos de servicio", .italian: "Termini di servizio", .chineseSimplified: "服务条款", .korean: "서비스 약관"],
        "Credits": [.japanese: "クレジット", .english: "Credits", .german: "Danksagungen", .french: "Crédits", .spanish: "Créditos", .italian: "Crediti", .chineseSimplified: "鸣谢", .korean: "크레딧"],
        "Color Theme": [.japanese: "カラーテーマを選択", .english: "Select Color Theme", .german: "Farbdesign wählen", .french: "Choisir le thème", .spanish: "Seleccionar tema", .italian: "Scegli tema", .chineseSimplified: "选择颜色主题", .korean: "색상 테마 선택"],
        "SOS Settings": [.japanese: "緊急連絡先設定", .english: "SOS Settings", .german: "SOS-Einstellungen", .french: "Réglages SOS", .spanish: "Ajustes SOS", .italian: "Impostazioni SOS", .chineseSimplified: "SOS设置", .korean: "SOS 설정"],
        "Contact Name": [.japanese: "連絡先氏名", .english: "Contact Name", .german: "Kontaktname", .french: "Nom du contact", .spanish: "Nombre de contacto", .italian: "Nome contatto", .chineseSimplified: "联系人姓名", .korean: "연락처 이름"],
        "Phone Number": [.japanese: "電話番号", .english: "Phone Number", .german: "Telefonnummer", .french: "Numéro de téléphone", .spanish: "Número de teléfono", .italian: "Numero di telefono", .chineseSimplified: "电话号码", .korean: "전화번호"],
        "User Name": [.japanese: "使用者の名前", .english: "User Name", .german: "Benutzername", .french: "Nom d'utilisateur", .spanish: "Nombre de usuario", .italian: "Nome utente", .chineseSimplified: "用户名", .korean: "사용자 이름"],
        "Emergency Contact": [.japanese: "緊急連絡先", .english: "Emergency Contact", .german: "Notfallkontakt", .french: "Contact d'urgence", .spanish: "Contacto de emergencia", .italian: "Contatto di emergenza", .chineseSimplified: "紧急联系人", .korean: "긴급 연락처"],
        "SOS Message Hint": [.japanese: "緊急時に現在地、時刻、バッテリー残量を指定の連絡先へ送信します。", .english: "Sends location, time, and battery level to your emergency contact in case of an emergency.", .german: "Sendet Standort, Zeit und Akku an Notfallkontakt.", .french: "Envoie position, heure et batterie au contact d'urgence.", .spanish: "Envía ubicación, hora y batería al contacto de emergencia.", .italian: "Invia posizione, ora e batteria al contatto d'emergenza.", .chineseSimplified: "紧急时向联系人发送位置、时间和电量。", .korean: "긴급 시 위치, 시간, 배터리를 연락처에 전송합니다."],
        "Location Info": [.japanese: "位置情報", .english: "Location Info", .german: "Standortinfo", .french: "Info localisation", .spanish: "Info ubicación", .italian: "Info posizione", .chineseSimplified: "位置信息", .korean: "위치 정보"],
        "Battery": [.japanese: "バッテリー", .english: "Battery", .german: "Akku", .french: "Batterie", .spanish: "Batería", .italian: "Batteria", .chineseSimplified: "电池", .korean: "배터리"],
        "No response. Please check.": [.japanese: "SOS信号が発信されました。確認してください。", .english: "An SOS signal has been sent. Please check.", .german: "SOS-Signal gesendet. Bitte prüfen.", .french: "Signal SOS envoyé. Veuillez vérifier.", .spanish: "Señal SOS enviada. Por favor compruebe.", .italian: "Segnale SOS inviato. Verificare.", .chineseSimplified: "已发送SOS信号。请检查。", .korean: "SOS 신호가 발신되었습니다. 확인해 주세요."],
        "SOS Warning": [.japanese: "緊急連絡先の未設定", .english: "SOS Not Configured", .german: "SOS nicht konfiguriert", .french: "SOS non configuré", .spanish: "SOS no configurado", .italian: "SOS non configurato", .chineseSimplified: "SOS未配置", .korean: "SOS 미설정"],
        "SOS Warning Message": [.japanese: "緊急連絡先または使用者氏名が設定されていません。\nこのまま開始しますか？", .english: "Emergency contact or user name is not set.\nDo you want to start anyway?", .german: "Notfallkontakt oder Name fehlt.\nTrotzdem starten?", .french: "Contact ou nom non défini.\nDémarrer quand même?", .spanish: "Contacto o nombre no definido.\n¿Iniciar de todos modos?", .italian: "Contatto o nome non impostato.\nContinuare comunque?", .chineseSimplified: "紧急联系人或用户名未设置。\n仍要开始吗？", .korean: "긴급 연락처 또는 사용자 이름이 설정되지 않았습니다.\n그대로 시작하시겠습니까?"],
        "SOS Button Warning Message": [.japanese: "緊急連絡先または使用者氏名が設定されていません。\nこのままSOSを発信しますか？", .english: "Emergency contact or user name is not set.\nDo you want to send SOS anyway?", .german: "Notfallkontakt oder Name fehlt.\nSOS trotzdem senden?", .french: "Contact ou nom non défini.\nEnvoyer SOS quand même?", .spanish: "Contacto o nombre no definido.\n¿Enviar SOS de todos modos?", .italian: "Contatto o nome non impostato.\nInviare SOS comunque?", .chineseSimplified: "紧急联系人或用户名未设置。\n仍要发送SOS吗？", .korean: "긴급 연락처 또는 사용자 이름이 설정되지 않았습니다.\n그대로 SOS를 발신하시겠습니까?"],
        "Set Contact": [.japanese: "設定画面へ", .english: "Set Contact", .german: "Kontakt einstellen", .french: "Définir contact", .spanish: "Configurar contacto", .italian: "Imposta contatto", .chineseSimplified: "设置联系人", .korean: "연락처 설정"],
        "Start Anyway": [.japanese: "無視して開始", .english: "Start Anyway", .german: "Trotzdem starten", .french: "Démarrer quand même", .spanish: "Iniciar de todos modos", .italian: "Avvia comunque", .chineseSimplified: "仍要开始", .korean: "그래도 시작"],
        "Send Anyway": [.japanese: "このまま発信", .english: "Send Anyway", .german: "Trotzdem senden", .french: "Envoyer quand même", .spanish: "Enviar de todos modos", .italian: "Invia comunque", .chineseSimplified: "仍要发送", .korean: "그래도 발신"],
        "Low Power Mode Warning": [.japanese: "省電力モードが有効なため、画面が暗くなることがあります。", .english: "Screen may dim due to Low Power Mode.", .german: "Energiesparmodus kann Bildschirm dimmen.", .french: "Mode économie d'énergie peut assombrir l'écran.", .spanish: "El modo ahorro puede oscurecer la pantalla.", .italian: "La modalità risparmio può oscurare lo schermo.", .chineseSimplified: "低功耗模式可能导致屏幕变暗。", .korean: "저전력 모드로 인해 화면이 어두워질 수 있습니다."],
        "Prevent Screen Dimming": [.japanese: "RowMode中の画面の暗転を防止", .english: "Prevent Screen Dimming during RowMode", .german: "Bildschirm im RowMode aktiv halten", .french: "Écran actif en RowMode", .spanish: "Mantener pantalla activa en RowMode", .italian: "Mantieni schermo attivo in RowMode", .chineseSimplified: "划桨模式中防止屏幕变暗", .korean: "조정 모드 중 화면 어두워짐 방지"],
        "Screen Dimming Warning Hint": [.japanese: "画面を常にONに保ちます。長時間の表示によって画面の焼き付きやバッテリー消耗の原因となる場合があります。", .english: "Keep the screen awake. Long-term usage may cause screen burn-in or battery drain.", .german: "Bildschirm aktiv. Langzeit kann Einbrennen/Akkuverlust verursachen.", .french: "Écran actif. Usage prolongé peut causer des dommages/batterie.", .spanish: "Pantalla activa. Uso prolongado puede causar quemado/batería.", .italian: "Schermo attivo. L'uso prolungato può causare burn-in/batteria.", .chineseSimplified: "保持屏幕常亮。长时间使用可能导致烧屏或耗电。", .korean: "화면을 항상 켜 둡니다. 장시간 사용 시 번인이나 배터리 소모가 발생할 수 있습니다."],
        "Map Type": [.japanese: "マップの種類", .english: "Map Type", .german: "Kartentyp", .french: "Type de carte", .spanish: "Tipo de mapa", .italian: "Tipo di mappa", .chineseSimplified: "地图类型", .korean: "지도 유형"],
        "Apple Maps": [.japanese: "Apple Maps", .english: "Apple Maps", .german: "Apple Maps", .french: "Plans Apple", .spanish: "Apple Maps", .italian: "Mappe Apple", .chineseSimplified: "苹果地图", .korean: "Apple 지도"],
        "Google Maps": [.japanese: "Google Maps", .english: "Google Maps", .german: "Google Maps", .french: "Google Maps", .spanish: "Google Maps", .italian: "Google Maps", .chineseSimplified: "谷歌地图", .korean: "구글 지도"],
        "Apple Maps & Google Maps": [.japanese: "両方 (Apple & Google)", .english: "Both (Apple & Google)", .german: "Beide (Apple & Google)", .french: "Les deux (Apple & Google)", .spanish: "Ambos (Apple & Google)", .italian: "Entrambe (Apple & Google)", .chineseSimplified: "两者(苹果和谷歌)", .korean: "둘 다 (Apple & Google)"],
        
        // MARK: - Subscription / Billing
        "RowPilot Premium": [.japanese: "RowPilot プレミアム", .english: "RowPilot Premium", .german: "RowPilot Premium", .french: "RowPilot Premium", .spanish: "RowPilot Premium", .italian: "RowPilot Premium", .chineseSimplified: "RowPilot 高级版", .korean: "RowPilot 프리미엄"],
        "Unlock all features and power up your rowing.": [.japanese: "すべての機能を開放して、練習をさらに効率的に。", .english: "Unlock all features and power up your rowing.", .german: "Alle Funktionen freischalten.", .french: "Débloquer toutes les fonctions.", .spanish: "Desbloquear todas las funciones.", .italian: "Sblocca tutte le funzioni.", .chineseSimplified: "解锁所有功能，提升划船训练。", .korean: "모든 기능을 해제하여 조정 훈련을 강화하세요."],
        "Upgrade RowPilot": [.japanese: "RowPilotをアップグレード", .english: "Upgrade RowPilot", .german: "RowPilot upgraden", .french: "Améliorer RowPilot", .spanish: "Mejorar RowPilot", .italian: "Aggiorna RowPilot", .chineseSimplified: "升级RowPilot", .korean: "RowPilot 업그레이드"],
        "Unlock premium features and reach your potential.": [.japanese: "プレミアム機能を開放して、あなたの可能性を引き出しましょう。", .english: "Unlock premium features and reach your potential.", .german: "Premium-Funktionen freischalten und Potenzial entfalten.", .french: "Débloquez les fonctions premium et atteignez votre potentiel.", .spanish: "Desbloquea funciones premium y alcanza tu potencial.", .italian: "Sblocca le funzioni premium e raggiungi il tuo potenziale.", .chineseSimplified: "解锁高级功能，发挥您的潜力。", .korean: "프리미엄 기능을 해제하여 잠재력을 발휘하세요."],
        "CURRENT PLAN": [.japanese: "現在のプラン", .english: "CURRENT PLAN", .german: "AKTUELLER PLAN", .french: "PLAN ACTUEL", .spanish: "PLAN ACTUAL", .italian: "PIANO ATTUALE", .chineseSimplified: "当前计划", .korean: "현재 플랜"],
        "Individual": [.japanese: "個人向け", .english: "Individual", .german: "Einzelperson", .french: "Individuel", .spanish: "Individual", .italian: "Individuale", .chineseSimplified: "个人版", .korean: "개인"],
        "For Managers": [.japanese: "マネージャー向け", .english: "For Managers", .german: "Für Manager", .french: "Pour les managers", .spanish: "Para managers", .italian: "Per manager", .chineseSimplified: "管理员版", .korean: "매니저용"],
        "For Coaches & Teams": [.japanese: "コーチ・団体向け", .english: "For Coaches & Teams", .german: "Für Trainer & Teams", .french: "Pour entraîneurs & équipes", .spanish: "Para entrenadores & equipos", .italian: "Per allenatori & squadre", .chineseSimplified: "教练和团队版", .korean: "코치 & 팀용"],
        "Subscriptions": [.japanese: "サブスクリプション", .english: "Subscriptions", .german: "Abonnements", .french: "Abonnements", .spanish: "Suscripciones", .italian: "Abbonamenti", .chineseSimplified: "订阅", .korean: "구독"],
        "Restore": [.japanese: "購入情報の復元", .english: "Restore Purchases", .german: "Käufe wiederherstellen", .french: "Restaurer les achats", .spanish: "Restaurar compras", .italian: "Ripristina acquisti", .chineseSimplified: "恢复购买", .korean: "구매 복원"],
        "購入情報の復元": [.japanese: "購入情報の復元", .english: "Restore Purchases", .german: "Käufe wiederherstellen", .french: "Restaurer les achats", .spanish: "Restaurar compras", .italian: "Ripristina acquisti", .chineseSimplified: "恢复购买", .korean: "구매 복원"],
        "次回更新予定のプラン": [.japanese: "次回更新予定のプラン", .english: "Next Plan on Renewal", .german: "Nächster Plan bei Verlängerung", .french: "Prochain forfait au renouvellement", .spanish: "Próximo plan en renovación", .italian: "Prossimo piano al rinnovo", .chineseSimplified: "下次续订计划", .korean: "다음 갱신 예정 플랜"],
        "Authentication Error": [.japanese: "認証エラー", .english: "Authentication Error", .german: "Authentifizierungsfehler", .french: "Erreur d'authentification", .spanish: "Error de autenticación", .italian: "Errore di autenticazione", .chineseSimplified: "认证错误", .korean: "인증 오류"],
        "Confirm your subscription purchase.": [.japanese: "サブスクリプションの購入を確定します。", .english: "Confirm your subscription purchase.", .german: "Abonnementkauf bestätigen.", .french: "Confirmer l'achat de l'abonnement.", .spanish: "Confirmar compra de suscripción.", .italian: "Conferma l'acquisto dell'abbonamento.", .chineseSimplified: "确认订阅购买。", .korean: "구독 구매를 확인합니다."],
        "Please authenticate to complete purchase.": [.japanese: "購入を完了するには認証が必要です。", .english: "Please authenticate to complete purchase.", .german: "Bitte authentifizieren, um den Kauf abzuschließen.", .french: "Veuillez vous authentifier pour finaliser l'achat.", .spanish: "Autentíquese para completar la compra.", .italian: "Autenticarsi per completare l'acquisto.", .chineseSimplified: "请验证身份以完成购买。", .korean: "구매를 완료하려면 인증해 주세요."],
        "Plan Details": [.japanese: "プラン詳細", .english: "Plan Details", .german: "Plandetails", .french: "Détails du plan", .spanish: "Detalles del plan", .italian: "Dettagli del piano", .chineseSimplified: "计划详情", .korean: "플랜 상세"],
        "Purchase": [.japanese: "購入する", .english: "Purchase", .german: "Kaufen", .french: "Acheter", .spanish: "Comprar", .italian: "Acquista", .chineseSimplified: "购买", .korean: "구매"],
        "You are currently subscribed to this plan.": [.japanese: "現在このプランを契約中です。", .english: "You are currently subscribed to this plan.", .german: "Sie haben diesen Plan abonniert.", .french: "Vous êtes abonné à ce plan.", .spanish: "Estás suscrito a este plan.", .italian: "Sei abbonato a questo piano.", .chineseSimplified: "您当前已订阅此计划。", .korean: "현재 이 플랜에 구독 중입니다."],
        "Included Features": [.japanese: "含まれる機能", .english: "Included Features", .german: "Enthaltene Funktionen", .french: "Fonctions incluses", .spanish: "Funciones incluidas", .italian: "Funzioni incluse", .chineseSimplified: "包含功能", .korean: "포함된 기능"],
        "Current Plan": [.japanese: "現在のプラン", .english: "Current Plan", .german: "Aktueller Plan", .french: "Plan actuel", .spanish: "Plan actual", .italian: "Piano attuale", .chineseSimplified: "当前计划", .korean: "현재 플랜"],
        "最大3人のメンバーにプラン共有可能。CSV出力、レースビュー等を開放": [.japanese: "最大3人のメンバーにプラン共有可能。CSV出力、レースビュー等を開放", .english: "Share plan with up to 3 members. Unlock CSV export, race view, etc."],
        "潮汐情報の確認": [.japanese: "潮汐情報の確認", .english: "Tide Information"],
        "GPSレート計": [.japanese: "GPSレート計", .english: "GPS Stroke Rate"],
        "PM5との1:1接続": [.japanese: "PM5との1:1接続", .english: "PM5 1:1 Connection"],
        "ForceCurveの表示": [.japanese: "ForceCurveの表示", .english: "Force Curve Display"],
        "複数人クルーの編成・管理": [.japanese: "複数人クルーの編成・管理", .english: "Multi-seat Crew Management", .german: "Mehrpersonen-Crew-Verwaltung", .french: "Gestion d'équipage multiple", .spanish: "Gestión de tripulación múltiple", .italian: "Gestione equipaggio multiplo", .chineseSimplified: "多人船员管理与编队", .korean: "다인승 크루 관리 및 편성"],
        "Stravaとの同期": [.japanese: "Stravaとの同期", .english: "Strava Sync"],
        "ゴーストレース機能": [.japanese: "ゴーストレース機能", .english: "Ghost Race"],
        "PM5と複数台接続機能": [.japanese: "PM5と複数台接続機能", .english: "PM5 Multi-Connection"],
        "リアルタイム一斉トレーニング": [.japanese: "リアルタイム一斉トレーニング", .english: "Real-time Bulk Workout"],
        "最大1名のメンバーとプランを共有": [.japanese: "最大1名のメンバーとプランを共有", .english: "Share plan with up to 1 member"],
        "CSV形式出力": [.japanese: "CSV形式出力", .english: "CSV Export"],
        "レースビュー開放": [.japanese: "レースビュー開放", .english: "Race View Unlock"],
        "高度なアナリティクス": [.japanese: "高度なアナリティクス", .english: "Advanced Analytics"],
        "最大3名のメンバーとプランを共有": [.japanese: "最大3名のメンバーとプランを共有", .english: "Share plan with up to 3 members"],
        
        // New sharing limit texts
        "マネージャープランの共有 (1名)": [.japanese: "マネージャープランの共有 (1名)", .english: "Share Manager Plan (1 member)"],
        "マネージャープランの共有 (3名)": [.japanese: "マネージャープランの共有 (3名)", .english: "Share Manager Plan (3 members)"],
        "「マネージャープラン」を1人に共有": [.japanese: "「マネージャープラン」を1人に共有", .english: "Share Manager Plan with 1 member"],
        "「マネージャープラン」を3人に共有": [.japanese: "「マネージャープラン」を3人に共有", .english: "Share Manager Plan with 3 members"],
        "メンバー管理 (最大30名)": [.japanese: "メンバー管理 (最大30名)", .english: "Member Management (up to 30)"],
        "メンバー管理 (最大100名)": [.japanese: "メンバー管理 (最大100名)", .english: "Member Management (up to 100)"],
        "レースビュー (エルゴ競走モード)": [.japanese: "レースビュー (エルゴ競走モード)", .english: "Race View (Erg Race Mode)"],
        "チーム内データ集約": [.japanese: "チーム内データ集約", .english: "Team Data Aggregation"],
        "個人指導者向け機能(Pro機能に加えてPM5複数台接続を開放)": [.japanese: "個人指導者向け機能(Pro機能に加えてPM5複数台接続を開放)", .english: "For individual coaches (Pro features + multi-PM5 connection)"],
        "高校部活やサークル向け。最大30名の部員を一元管理し、マネージャープランを他1名に共有してチーム運営を円滑にします。": [.japanese: "高校部活やサークル向け。最大30名の部員を一元管理し、マネージャープランを他1名に共有してチーム運営を円滑にします。", .english: "For high school and club teams. Centrally manage up to 30 members and share manager plan with 1 coach."],
        "顧問・監督・強豪校向け最上位プラン。最大100名の部員管理、複数指導者体制（管理3名/共有3名）、レースビュー、CSV出力など高度な指導・選考をフルサポートします。": [.japanese: "顧問・監督・強豪校向け最上位プラン。最大100名の部員管理、複数指導者体制（管理3名/共有3名）、レースビュー、CSV出力など高度な指導・選考をフルサポートします。", .english: "Top plan for advisors and head coaches. Fully supports up to 100 members, multi-coach staff (3 admins / 3 shares), Race View, and CSV export."],
        "初回1ヶ月無料トライアル": [.japanese: "初回1ヶ月無料トライアル", .english: "1-Month Free Trial"],
        "1ヶ月無料で試す": [.japanese: "1ヶ月無料で試す", .english: "Try 1 Month Free"],
        "1ヶ月無料": [.japanese: "1ヶ月無料", .english: "1 Mo Free"],
        "初月無料": [.japanese: "初月無料", .english: "1st Mo Free"],
        "初回1ヶ月は無料です。トライアル終了の24時間前までにキャンセルすれば請求は発生しません。": [.japanese: "初回1ヶ月は無料です。トライアル終了の24時間前までにキャンセルすれば請求は発生しません。", .english: "The first month is free. Cancel at least 24 hours before the trial ends to avoid any charge."],
        "選手個人向け上位プラン": [.japanese: "選手個人向け上位プラン", .english: "Advanced Plan for Athletes"],
        "個人指導者・コーチ向け": [.japanese: "個人指導者・コーチ向け", .english: "For Individual Coaches"],
        "高校部活・サークル向け": [.japanese: "高校部活・サークル向け", .english: "For High School & Club Teams"],
        "顧問・監督・強豪校向け最上位": [.japanese: "顧問・監督・強豪校向け最上位", .english: "Top Plan for Head Coaches & Teams"],
        "個人アスリート向け": [.japanese: "個人アスリート向け", .english: "For Individual Athletes"],
        "コーチ・マネージャー向け": [.japanese: "コーチ・マネージャー向け", .english: "For Coaches & Managers"],
        "部活・チーム・顧問向け": [.japanese: "部活・チーム・顧問向け", .english: "For Teams & Head Coaches"],
        "1人に「マネージャープラン」を共有、30人のメンバーをまとめて管理、AIとテンプレート型の分析機能(準備中)": [.japanese: "1人に「マネージャープラン」を共有、30人のメンバーをまとめて管理、AIとテンプレート型の分析機能(準備中)", .english: "Share Manager Plan with 1 member, manage 30 members, template-based AI analytics (coming soon)"],
        "3人に「マネージャープラン」を共有、3人を管理者に指定、最大100人をメンバー化": [.japanese: "3人に「マネージャープラン」を共有、3人を管理者に指定、最大100人をメンバー化", .english: "Share Manager Plan with 3 members, specify 3 admins, up to 100 members"],
        "チーム作成にはプランのアップグレードが必要です": [.japanese: "チーム作成にはプランのアップグレードが必要です", .english: "Plan upgrade required to create a team"],
        "チームの作成・管理機能を利用するには、TeamプランまたはMAXプランへのご加入が必要です。": [.japanese: "チームの作成・管理機能を利用するには、TeamプランまたはMAXプランへのご加入が必要です。", .english: "A subscription to Team or MAX plan is required to create and manage teams."],
        "チーム機能を開放する (Team / MAX)": [.japanese: "チーム機能を開放する (Team / MAX)", .english: "Unlock Team Features (Team / MAX)"],
        "プランを確認する": [.japanese: "プランを確認する", .english: "View Plans", .german: "Pläne ansehen", .french: "Voir les plans", .spanish: "Ver planes", .italian: "Vedi piani", .chineseSimplified: "查看计划", .korean: "플랜 확인"],
        "Contact": [.japanese: "お問い合わせ", .english: "Contact", .german: "Kontakt", .french: "Contact", .spanish: "Contacto", .italian: "Contatto", .chineseSimplified: "联系", .korean: "문의"],
        "Contact Us": [.japanese: "お問い合わせする", .english: "Contact Us", .german: "Kontaktieren Sie uns", .french: "Nous contacter", .spanish: "Contáctenos", .italian: "Contattaci", .chineseSimplified: "联系我们", .korean: "문의하기"],
        "Location of Issue (Required)": [.japanese: "問題の発生箇所 (必須)", .english: "Location of Issue (Required)", .german: "Problemort (Pflichtfeld)", .french: "Emplacement du problème (requis)", .spanish: "Ubicación del problema (obligatorio)", .italian: "Posizione del problema (obbligatorio)", .chineseSimplified: "问题发生位置（必填）", .korean: "문제 발생 위치 (필수)"],
        "Inquiry Content (Required)": [.japanese: "お問い合わせ内容 (必須)", .english: "Inquiry Content (Required)", .german: "Anfrageninhalt (Pflichtfeld)", .french: "Contenu de l'enquête (requis)", .spanish: "Contenido de la consulta (obligatorio)", .italian: "Contenuto della richiesta (obbligatorio)", .chineseSimplified: "咨询内容（必填）", .korean: "문의 내용 (필수)"],
        "Email Address (Optional)": [.japanese: "メールアドレス (任意)", .english: "Email Address (Optional)", .german: "E-Mail-Adresse (optional)", .french: "Adresse e-mail (optionnelle)", .spanish: "Correo electrónico (opcional)", .italian: "Indirizzo e-mail (opzionale)", .chineseSimplified: "邮箱地址（选填）", .korean: "이메일 주소 (선택)"],
        "Email Description": [.japanese: "返信が必要な場合はご記入ください", .english: "Please enter if you require a response", .german: "Eingeben wenn Antwort gewünscht", .french: "Entrez si vous souhaitez une réponse", .spanish: "Ingrese si requiere respuesta", .italian: "Inserire se si desidera risposta", .chineseSimplified: "如需回复请填写", .korean: "회신이 필요한 경우 입력해 주세요"],
        "Confirm Inquiry": [.japanese: "入力内容の確認", .english: "Confirm Inquiry", .german: "Anfrage bestätigen", .french: "Confirmer l'enquête", .spanish: "Confirmar consulta", .italian: "Conferma richiesta", .chineseSimplified: "确认咨询内容", .korean: "문의 내용 확인"],
        "Send with this content": [.japanese: "この内容で送信する", .english: "Send with this content", .german: "Mit diesem Inhalt senden", .french: "Envoyer avec ce contenu", .spanish: "Enviar con este contenido", .italian: "Invia con questo contenuto", .chineseSimplified: "以此内容发送", .korean: "이 내용으로 전송"],
        "Please select": [.japanese: "選択してください", .english: "Please select", .german: "Bitte auswählen", .french: "Veuillez sélectionner", .spanish: "Por favor seleccione", .italian: "Selezionare", .chineseSimplified: "请选择", .korean: "선택해 주세요"],
        "Invalid email address format": [.japanese: "メールアドレスの形式が正しくありません", .english: "Invalid email address format", .german: "Ungültige E-Mail-Adresse", .french: "Format d'e-mail invalide", .spanish: "Formato de correo inválido", .italian: "Formato e-mail non valido", .chineseSimplified: "邮箱格式不正确", .korean: "이메일 형식이 올바르지 않습니다"],
        "Proceed to Confirm": [.japanese: "確認画面へ", .english: "Proceed to Confirm", .german: "Zur Bestätigung", .french: "Procéder à la confirmation", .spanish: "Proceder a confirmar", .italian: "Procedi alla conferma", .chineseSimplified: "前往确认页面", .korean: "확인 화면으로"],
        "Page:": [.japanese: "ページ:", .english: "Page:", .german: "Seite:", .french: "Page:", .spanish: "Página:", .italian: "Pagina:", .chineseSimplified: "页面:", .korean: "페이지:"],
        "Element:": [.japanese: "要素:", .english: "Element:", .german: "Element:", .french: "Élément:", .spanish: "Elemento:", .italian: "Elemento:", .chineseSimplified: "元素:", .korean: "요소:"],
        "Email:": [.japanese: "メールアドレス:", .english: "Email:", .german: "E-Mail:", .french: "E-mail:", .spanish: "Correo:", .italian: "E-mail:", .chineseSimplified: "邮箱:", .korean: "이메일:"],
        "No input": [.japanese: "入力なし", .english: "No input", .german: "Keine Eingabe", .french: "Aucune saisie", .spanish: "Sin entrada", .italian: "Nessun input", .chineseSimplified: "未输入", .korean: "입력 없음"],
        "Yes": [.japanese: "含める", .english: "Yes", .german: "Ja", .french: "Oui", .spanish: "Sí", .italian: "Sì", .chineseSimplified: "是", .korean: "예"],
        "No": [.japanese: "含めない", .english: "No", .german: "Nein", .french: "Non", .spanish: "No", .italian: "No", .chineseSimplified: "否", .korean: "아니오"],
        
        // MARK: - Landscape View / Metrics
        "Distance_M": [.japanese: "距離", .english: "Dist", .german: "Distanz", .french: "Distance", .spanish: "Dist", .italian: "Dist", .chineseSimplified: "距离", .korean: "거리"],
        "Time": [.japanese: "時間", .english: "Time", .german: "Zeit", .french: "Temps", .spanish: "Tiempo", .italian: "Tempo", .chineseSimplified: "时间", .korean: "시간"],
        "Pace": [.japanese: "500m ペース", .english: "500m Pace", .german: "500m Pace", .french: "Pace 500m", .spanish: "Ritmo 500m", .italian: "Passo 500m", .chineseSimplified: "500m配速", .korean: "500m 페이스"],
        "SPM": [.japanese: "SPM", .english: "SPM", .german: "SPM", .french: "SPM", .spanish: "SPM", .italian: "SPM", .chineseSimplified: "SPM", .korean: "SPM"],
        "Save Record": [.japanese: "記録を保存", .english: "Save Record", .german: "Aufzeichnung speichern", .french: "Enregistrer", .spanish: "Guardar registro", .italian: "Salva record", .chineseSimplified: "保存记录", .korean: "기록 저장"],
        "Save Message": [.japanese: "この練習記録を保存しますか？", .english: "Save this session?", .german: "Diese Einheit speichern?", .french: "Enregistrer cette séance?", .spanish: "¿Guardar esta sesión?", .italian: "Salvare questa sessione?", .chineseSimplified: "保存本次训练记录吗？", .korean: "이 연습 기록을 저장하시겠습니까?"],
        "Save": [.japanese: "保存", .english: "Save", .german: "Speichern", .french: "Enregistrer", .spanish: "Guardar", .italian: "Salva", .chineseSimplified: "保存", .korean: "저장"],
        "Discard": [.japanese: "破棄", .english: "Discard", .german: "Verwerfen", .french: "Ignorer", .spanish: "Descartar", .italian: "Scarta", .chineseSimplified: "丢弃", .korean: "폐기"],
        "SOS_Press": [.japanese: "長押しで緊急連絡", .english: "Hold for SOS", .german: "Halten für SOS", .french: "Maintenir pour SOS", .spanish: "Mantener para SOS", .italian: "Tieni premuto per SOS", .chineseSimplified: "长按发送SOS", .korean: "길게 눌러 SOS"],
        "SOS_Hold_2s": [.japanese: "2秒間長押し", .english: "Hold for 2s", .german: "2 Sek. halten", .french: "Maintenir 2s", .spanish: "Mantener 2s", .italian: "Tieni 2s", .chineseSimplified: "长按2秒", .korean: "2초간 길게 누르기"],
        "SOS_Hold_1_5s": [.japanese: "長押しで緊急連絡", .english: "Hold for SOS", .german: "Halten für SOS", .french: "Maintenir pour SOS", .spanish: "Mantener para SOS", .italian: "Tieni premuto per SOS", .chineseSimplified: "长按发送SOS", .korean: "길게 눌러 SOS"],
        
        "Count": [.japanese: "回数", .english: "Count", .german: "Anzahl", .french: "Nombre", .spanish: "Conteo", .italian: "Conteggio", .chineseSimplified: "次数", .korean: "횟수"],
        "Pause": [.japanese: "一時停止", .english: "Pause", .german: "Pause", .french: "Pause", .spanish: "Pausa", .italian: "Pausa", .chineseSimplified: "暂停", .korean: "일시정지"],
        "Resume": [.japanese: "再開", .english: "Resume", .german: "Fortsetzen", .french: "Reprendre", .spanish: "Reanudar", .italian: "Riprendi", .chineseSimplified: "继续", .korean: "재개"],
        "Stop": [.japanese: "停止", .english: "Stop", .german: "Stopp", .french: "Arrêter", .spanish: "Detener", .italian: "Stop", .chineseSimplified: "停止", .korean: "정지"],
        "End": [.japanese: "終了", .english: "End", .german: "Beenden", .french: "Terminer", .spanish: "Finalizar", .italian: "Termina", .chineseSimplified: "结束", .korean: "종료"],
        "Stroke Count": [.japanese: "ストローク数", .english: "Strokes", .german: "Schläge", .french: "Coups", .spanish: "Paladas", .italian: "Colpi", .chineseSimplified: "划桨次数", .korean: "스트로크 수"],
        "Dist/Stroke": [.japanese: "ストロークあたり距離", .english: "Dist/Stroke", .german: "Dist/Schlag", .french: "Dist/Coup", .spanish: "Dist/Palada", .italian: "Dist/Colpo", .chineseSimplified: "每桨距离", .korean: "스트로크당 거리"],
        "Display Settings": [.japanese: "表示設定", .english: "Display Settings", .german: "Anzeigeeinstellungen", .french: "Réglages d'affichage", .spanish: "Config. de pantalla", .italian: "Impostazioni schermo", .chineseSimplified: "显示设置", .korean: "표시 설정"],
        "Left Element": [.japanese: "左下の表示項目", .english: "Left Display Item", .german: "Linkes Element", .french: "Élément gauche", .spanish: "Elemento izquierdo", .italian: "Elemento sinistro", .chineseSimplified: "左侧显示项", .korean: "좌측 표시 항목"],
        "Right Element": [.japanese: "右下の表示項目", .english: "Right Display Item", .german: "Rechtes Element", .french: "Élément droit", .spanish: "Elemento derecho", .italian: "Elemento destro", .chineseSimplified: "右侧显示项", .korean: "우측 표시 항목"],
        "Motion Sensitivity": [.japanese: "モーション感度 (G)", .english: "Motion Sensitivity (G)", .german: "Bewegungsempfindlichkeit (G)", .french: "Sensibilité mouvement (G)", .spanish: "Sensibilidad movimiento (G)", .italian: "Sensibilità moto (G)", .chineseSimplified: "运动灵敏度 (G)", .korean: "모션 감도 (G)"],
        "Motion Sensitivity Hint": [.japanese: "値が小さいほど弱い動きも検知します（標準: 0.10 G）", .english: "Lower values detect lighter motion (Default: 0.10 G)", .german: "Kleinere Werte erkennen schwächere Bewegungen (Standard: 0.10 G)", .french: "Plus bas = plus sensible aux mouvements légers (Défaut : 0.10 G)", .spanish: "Menor valor detecta movimientos más suaves (Predet.: 0.10 G)", .italian: "Valori bassi rilevano movimenti più leggeri (Default: 0.10 G)", .chineseSimplified: "数值越小越灵敏（默认: 0.10 G）", .korean: "값이 낮을수록 약한 움직임도 감지 (기본: 0.10 G)"],
        
        // MARK: - Portrait View
        "Rowing Mode": [.japanese: "乗艇モード", .english: "Rowing Mode", .german: "Rudermodus", .french: "Mode aviron", .spanish: "Modo remo", .italian: "Modalità canottaggio", .chineseSimplified: "划船模式", .korean: "조정 모드"],
        "Waiting for GPS": [.japanese: "GPS測位中...", .english: "Waiting for GPS...", .german: "Warte auf GPS...", .french: "Attente GPS...", .spanish: "Esperando GPS...", .italian: "In attesa GPS...", .chineseSimplified: "等待GPS...", .korean: "GPS 대기 중..."],
        "Ready": [.japanese: "準備完了", .english: "Ready", .german: "Bereit", .french: "Prêt", .spanish: "Listo", .italian: "Pronto", .chineseSimplified: "就绪", .korean: "준비 완료"],
        
        "Record Detail": [.japanese: "記録詳細", .english: "Record Detail", .german: "Aufzeichnungsdetails", .french: "Détails de séance", .spanish: "Detalle de registro", .italian: "Dettagli sessione", .chineseSimplified: "记录详情", .korean: "기록 상세"],
        "Try recording a session": [.japanese: "練習を記録してみましょう", .english: "Try recording a session.", .german: "Starten Sie eine Aufzeichnung.", .french: "Enregistrez une séance.", .spanish: "Registre una sesión.", .italian: "Registra una sessione.", .chineseSimplified: "尝试记录一次训练", .korean: "연습을 기록해 보세요."],
        "Sort By": [.japanese: "並び替え", .english: "Sort By", .german: "Sortieren nach", .french: "Trier par", .spanish: "Ordenar por", .italian: "Ordina per", .chineseSimplified: "排序方式", .korean: "정렬 기준"],
        "Route": [.japanese: "経路", .english: "Route", .german: "Route", .french: "Parcours", .spanish: "Ruta", .italian: "Percorso", .chineseSimplified: "路线", .korean: "경로"],
        "New Tag": [.japanese: "新しいタグ", .english: "New Tag", .german: "Neues Tag", .french: "Nouveau tag", .spanish: "Nueva etiqueta", .italian: "Nuovo tag", .chineseSimplified: "新标签", .korean: "새 태그"],
        "No Tags": [.japanese: "タグなし", .english: "No Tags", .german: "Keine Tags", .french: "Aucun tag", .spanish: "Sin etiquetas", .italian: "Nessun tag", .chineseSimplified: "无标签", .korean: "태그 없음"],
        "No Notes": [.japanese: "メモなし", .english: "No Notes", .german: "Keine Notizen", .french: "Aucune note", .spanish: "Sin notas", .italian: "Nessuna nota", .chineseSimplified: "无备注", .korean: "메모 없음"],
        
        // Record List
        "Records": [.japanese: "練習記録一覧", .english: "History", .german: "Verlauf", .french: "Historique", .spanish: "Historial", .italian: "Cronologia", .chineseSimplified: "训练记录", .korean: "기록 목록"],
        "No Records": [.japanese: "記録がありません", .english: "No Records", .german: "Keine Aufzeichnungen", .french: "Aucun enregistrement", .spanish: "Sin registros", .italian: "Nessun record", .chineseSimplified: "暂无记录", .korean: "기록 없음"],
        "Fetching information...": [.japanese: "情報取得中...", .english: "Fetching info...", .german: "Lade Daten...", .french: "Chargement...", .spanish: "Cargando...", .italian: "Caricamento...", .chineseSimplified: "获取信息中...", .korean: "정보 가져오는 중..."],
        
        // MARK: - common
        "Close": [.japanese: "閉じる", .english: "Close", .german: "Schließen", .french: "Fermer", .spanish: "Cerrar", .italian: "Chiudi", .chineseSimplified: "关闭", .korean: "닫기"],
        "Edit": [.japanese: "編集", .english: "Edit", .german: "Bearbeiten", .french: "Modifier", .spanish: "Editar", .italian: "Modifica", .chineseSimplified: "编辑", .korean: "편집"],
        "Done": [.japanese: "完了", .english: "Done", .german: "Fertig", .french: "Terminé", .spanish: "Listo", .italian: "Fatto", .chineseSimplified: "完成", .korean: "완료"],
        "Notes": [.japanese: "メモ", .english: "Notes", .german: "Notizen", .french: "Notes", .spanish: "Notas", .italian: "Note", .chineseSimplified: "备注", .korean: "메모"],
        "Tags": [.japanese: "タグ", .english: "Tags", .german: "Tags", .french: "Tags", .spanish: "Etiquetas", .italian: "Tag", .chineseSimplified: "标签", .korean: "태그"],
        "Add Tag": [.japanese: "タグを追加", .english: "Add Tag", .german: "Tag hinzufügen", .french: "Ajouter tag", .spanish: "Agregar etiqueta", .italian: "Aggiungi tag", .chineseSimplified: "添加标签", .korean: "태그 추가"],
        
        // Record Detail
        "Performance": [.japanese: "パフォーマンス", .english: "Performance", .german: "Leistung", .french: "Performance", .spanish: "Rendimiento", .italian: "Prestazione", .chineseSimplified: "表现", .korean: "퍼포먼스"],
        "Avg Pace": [.japanese: "平均ペース", .english: "Avg Pace", .german: "Ø Pace", .french: "Allure moy.", .spanish: "Ritmo prom.", .italian: "Passo medio", .chineseSimplified: "平均配速", .korean: "평균 페이스"],
        "Avg SPM": [.japanese: "平均SPM", .english: "Avg SPM", .german: "Ø SPM", .french: "SPM moy.", .spanish: "SPM prom.", .italian: "SPM medio", .chineseSimplified: "平均SPM", .korean: "평균 SPM"],
        "Avg Speed": [.japanese: "平均速度", .english: "Avg Speed", .german: "Ø Geschwindigkeit", .french: "Vitesse moy.", .spanish: "Velocidad prom.", .italian: "Velocità media", .chineseSimplified: "平均速度", .korean: "평균 속도"],
        "Duration": [.japanese: "時間", .english: "Duration", .german: "Dauer", .french: "Durée", .spanish: "Duración", .italian: "Durata", .chineseSimplified: "时长", .korean: "시간"],
        
        // MARK: - Terms View
        "Privacy Policy": [.japanese: "プライバシーポリシー", .english: "Privacy Policy", .german: "Datenschutzerklärung", .french: "Politique de confidentialité", .spanish: "Política de privacidad", .italian: "Informativa sulla privacy", .chineseSimplified: "隐私政策", .korean: "개인정보처리방침"],
        "Terms & Privacy": [.japanese: "利用規約・プライバシー", .english: "Terms & Privacy", .german: "Bedingungen & Datenschutz", .french: "Conditions & Confidentialité", .spanish: "Términos y privacidad", .italian: "Termini e privacy", .chineseSimplified: "条款与隐私", .korean: "약관 및 개인정보"],
        "Open Web Terms": [.japanese: "Web版の利用規約を開く", .english: "Open Web Terms of Use", .german: "Web-Nutzungsbedingungen öffnen", .french: "Ouvrir les conditions sur le Web", .spanish: "Abrir términos en la web", .italian: "Apri termini sul Web", .chineseSimplified: "打开网页版服务条款", .korean: "웹 이용약관 열기"],
        "Terms_LastUpdated": [
            .japanese: "適用日: 2026年12月3日",
            .english: "Effective Date: December 3, 2026",
            .german: "Gültig ab: 3. Dezember 2026",
            .french: "Date d'entrée en vigueur : 3 décembre 2026",
            .spanish: "Fecha de aplicación: 3 de diciembre de 2026",
            .italian: "Data di entrata in vigore: 3 dicembre 2026",
            .chineseSimplified: "生效日期：2026年12月3日",
            .korean: "적용일: 2026년 12월 3일"
        ],
        "Term_1_Title": [
            .japanese: "1. はじめに",
            .english: "1. Introduction",
            .german: "1. Einleitung",
            .french: "1. Introduction",
            .spanish: "1. Introducción",
            .italian: "1. Introduzione",
            .chineseSimplified: "1. 引言",
            .korean: "1. 개요"
        ],
        "Term_1_Content": [.japanese: """
        本利用規約（以下「本規約」といいます。）は、RowPilot（以下「本アプリ」といいます。）およびWebチームポータル（rowpilot.jp/teams/）を含む関連サービス（総称して「本サービス」といいます。）の利用条件を定めるものです。ユーザーは、本サービスを利用することにより、本規約に同意したものとみなされます。
        また、本サービスは個人により開発・運営されており、提供内容は予告なく変更される場合があります。
        """, .english: """
        These Terms of Use ("Terms") set forth the conditions governing the use of RowPilot ("App") and related services including the Web Team Portal (rowpilot.jp/teams/) (collectively, the "Service"). By using the Service, you are deemed to have agreed to these Terms.
        Please note that the Service is developed and operated by an individual, and its features may be modified without prior notice.
        """, .german: """
        Diese Nutzungsbedingungen regeln die Nutzung von RowPilot und der zugehörigen Dienste einschließlich des Web-Team-Portals (rowpilot.jp/teams/). Mit der Nutzung des Dienstes gelten diese Bedingungen als akzeptiert.
        Der Dienst wird von einer Einzelperson entwickelt und betrieben; Funktionen können ohne vorherige Ankündigung geändert werden.
        """, .french: """
        Les présentes Conditions régissent l'utilisation de RowPilot et des services associés, y compris le Portail Web Équipes (rowpilot.jp/teams/). En utilisant le Service, vous acceptez ces Conditions.
        Le Service est développé et exploité à titre individuel et peut être modifié sans préavis.
        """, .spanish: """
        Estos Términos regulan el uso de RowPilot y los servicios relacionados, incluido el Portal Web de Equipos (rowpilot.jp/teams/). Al usar el Servicio, aceptas estos Términos.
        El Servicio es desarrollado y operado de forma individual y sus funciones pueden modificarse sin previo aviso.
        """, .italian: """
        I presenti Termini regolano l'uso di RowPilot e dei servizi associati, incluso il Portale Web Team (rowpilot.jp/teams/). Utilizzando il Servizio, accetti questi Termini.
        Il Servizio è sviluppato e gestito da un singolo sviluppatore e può essere modificato senza preavviso.
        """, .chineseSimplified: """
        本服务条款规定了 RowPilot 及包括网页团队门户（rowpilot.jp/teams/）在内的相关服务的使用条件。使用本服务即视为您同意本条款。
        本服务由个人开发并运营，所提供的内容可能会在不预先通知的情况下发生变更。
        """, .korean: """
        본 이용약관은 RowPilot 및 웹 팀 포털(rowpilot.jp/teams/)을 포함한 관련 서비스의 이용 조건을 정합니다. 본 서비스를 이용함으로써 본 약관에 동의한 것으로 간주됩니다.
        본 서비스는 개인이 개발·운영하며 제공 내용은 사전 예고 없이 변경될 수 있습니다.
        """],
        "Term_2_Title": [
            .japanese: "2. 本アプリの目的",
            .english: "2. Purpose of the App",
            .german: "2. Zweck der App",
            .french: "2. Objectif de l'application",
            .spanish: "2. Finalidad de la aplicación",
            .italian: "2. Scopo dell'app",
            .chineseSimplified: "2. 本应用的目的",
            .korean: "2. 본 앱의 목적"
        ],
        "Term_2_Content": [.japanese: """
        本アプリは、ローイング、またはそれに関わる練習の記録・分析・振り返り・チーム内での情報共有を補助することを目的としています。
        競技成績の保証、健康・安全の保証を行うものではありません。
        """, .english: """
        The App is intended to assist in recording, analyzing, reviewing, and sharing rowing and related training sessions within teams.
        It makes no guarantees regarding competitive performance, health, or safety.
        """, .german: """
        Die App unterstützt die Aufzeichnung, Analyse, Auswertung und teaminterne Freigabe von Rudertraining.
        Sie übernimmt keine Garantie für sportliche Leistungen, Gesundheit oder Sicherheit.
        """, .french: """
        L'Application vise à faciliter l'enregistrement, l'analyse, le suivi et le partage d'équipe des entraînements d'aviron.
        Elle ne garantit ni les performances, ni la santé, ni la sécurité.
        """, .spanish: """
        La Aplicación ayuda a registrar, analizar, revisar y compartir en equipo entrenamientos de remo.
        No garantiza rendimiento deportivo, salud ni seguridad.
        """, .italian: """
        L'App supporta la registrazione, l'analisi, la revisione e la condivisione in team degli allenamenti di canottaggio.
        Non garantisce prestazioni sportive, salute o sicurezza.
        """, .chineseSimplified: """
        本应用旨在辅助记录、分析、回顾以及在团队内共享赛艇及相关训练。
        本应用不对竞技成绩、健康状况或人身安全作任何保证。
        """, .korean: """
        본 앱은 조정 및 관련 훈련의 기록, 분석, 회고 및 팀 내 공유를 보조하기 위한 목적의 앱입니다.
        경기 성적이나 건강 및 안전을 보장하지 않습니다.
        """],
        "Term_3_Title": [
            .japanese: "3. 安全について",
            .english: "3. Safety",
            .german: "3. Sicherheitshinweise",
            .french: "3. Sécurité",
            .spanish: "3. Sobre la seguridad",
            .italian: "3. Sicurezza",
            .chineseSimplified: "3. 安全注意事项",
            .korean: "3. 안전에 대하여"
        ],
        "Term_3_Content": [.japanese: """
        本アプリは、水上での使用を想定した機能を含んでいます。水上で本アプリを操作する際は、周囲の状況および自身の安全に十分配慮し、危険が生じるおそれがある場合には、直ちに使用を中止してください。
        水上での本アプリの使用に伴い、端末の紛失や故障、または衝突事故等が生じた場合においても、当方は一切の責任を負いません。ユーザー自身の責任においてご利用ください。
        """, .english: """
        The App includes features designed for use on the water. When operating the App on the water, pay close attention to surrounding conditions and your own safety, and immediately discontinue use whenever any hazard may arise.
        We assume no liability whatsoever for lost or damaged devices, collisions, or other accidents occurring during on-water use. Please use the App strictly at your own risk.
        """, .german: """
        Die App enthält Funktionen für den Einsatz auf dem Wasser. Achten Sie stets auf Ihre Umgebung und Sicherheit und beenden Sie die Nutzung bei Gefahr sofort.
        Für Verlust, Beschädigung, Kollisionen oder Unfälle auf dem Wasser haften wir nicht. Die Nutzung erfolgt auf eigene Gefahr.
        """, .french: """
        L'Application inclut des fonctions destinées à l'eau. Surveillez votre environnement et votre sécurité et cessez toute manipulation en cas de danger.
        Nous déclinons toute responsabilité en cas de perte, panne, collision ou accident sur l'eau. Utilisation à vos propres risques.
        """, .spanish: """
        La Aplicación incluye funciones para uso en el agua. Presta atención al entorno y a tu seguridad, y detén su uso de inmediato ante cualquier peligro.
        No asumimos responsabilidad por pérdida, avería, colisiones o accidentes en el agua. Úsala bajo tu propia responsabilidad.
        """, .italian: """
        L'App include funzioni per l'uso in acqua. Presta attenzione all'ambiente e alla sicurezza e interrompi subito l'uso in caso di pericolo.
        Non rispondiamo di perdita, danni, collisioni o incidenti in acqua. L'uso è a proprio rischio.
        """, .chineseSimplified: """
        本应用包含适用于水上训练的功能。在水上操作时请务必注意周围环境与自身安全，如有危险请立即停止使用。
        因水上使用导致的设备丢失、损坏或碰撞事故等，开发方概不承担责任，请自行承担风险。
        """, .korean: """
        본 앱에는 수상 사용을 상정한 기능이 포함되어 있습니다. 수상에서 조작할 때는 주변과 안전에 주의하고 위험 시 즉시 중단해 주십시오.
        기기 분실·고장·충돌 사고 등에 대해 당사는 책임을 지지 않으며 본인 책임하에 이용해야 합니다.
        """],
        "Term_4_Title": [
            .japanese: "4. 取得・利用する情報",
            .english: "4. Information Collected and Used",
            .german: "4. Erhobene und genutzte Informationen",
            .french: "4. Informations collectées et utilisées",
            .spanish: "4. Información recopilada y utilizada",
            .italian: "4. Informazioni raccolte e utilizzate",
            .chineseSimplified: "4. 获取与使用的信息",
            .korean: "4. 수집 및 이용하는 정보"
        ],
        "Term_4_Content": [.japanese: """
        本サービスは、機能提供のため以下の情報を取得・利用する場合があります。
        • 位置情報（GPS）：距離・速度・ペース・経路の記録、最寄り潮汐観測所・気象情報の取得、SOS作成および任意のお問い合わせ添付のため
        • Bluetooth：Concept2 PM5エルゴメーターおよび標準BLE心拍センサーからのトレーニング数値・心拍数取得のため
        • NFC：対応するエルゴメーターとの近接接続補助のため
        • モーションセンサー：水上でのストロークレート（SPM）および旋回検出のため
        • 時刻・端末情報・ユーザー設定（表示名、体重、RPE、メモ、クルー情報等）
        • Web認証およびお問い合わせ入力内容（任意のメールアドレスを含む）
        詳細は別途定めるプライバシーポリシーに従います。
        """, .english: """
        The Service may obtain and use the following information to provide its features:
        • Location (GPS): distance, speed, pace, and route recording, nearest tide station and weather forecasts, SOS messages, and optional inquiry attachments.
        • Bluetooth: training metrics and heart rate data from Concept2 PM5 ergometers and standard BLE heart rate sensors.
        • NFC: proximity pairing assistance with supported ergometers.
        • Motion sensors: on-water stroke rate (SPM) and turning detection.
        • Time, device info, and user settings (display name, body weight, RPE, notes, crew details, etc.).
        • Web authentication and inquiry submissions (including optional email addresses).
        Handling details are governed by our Privacy Policy.
        """, .german: """
        Der Dienst kann folgende Informationen verarbeiten:
        • Standort (GPS): Distanz, Geschwindigkeit, Pace, Route, Gezeiten, Wetter, SOS und optionale Support-Anhänge.
        • Bluetooth: Trainingswerte und Herzfrequenz von Concept2 PM5 und BLE-Herzfrequenzsensoren.
        • NFC: Nahbereichskopplung mit kompatiblen Ergometern.
        • Bewegungssensoren: Schlagzahl (SPM) und Wendeerkennung.
        • Zeit, Gerätedaten, Nutzereinstellungen (Name, Gewicht, RPE, Notizen, Crew).
        • Web-Authentifizierung und Kontaktanfragen (inkl. optionaler E-Mail).
        Details regelt unsere Datenschutzerklärung.
        """, .french: """
        Le Service peut collecter et utiliser :
        • Localisation (GPS) : distance, vitesse, allure, tracé, marées, météo, SOS et pièce jointe facultative de contact.
        • Bluetooth : données Concept2 PM5 et capteurs cardiaques BLE standards.
        • NFC : aide au couplage par proximité.
        • Capteurs de mouvement : cadence (SPM) et détection de virages.
        • Heure, appareil et réglages (nom, poids, RPE, notes, équipage).
        • Authentification Web et formulaire de contact (e-mail facultatif inclus).
        Voir notre Politique de confidentialité pour plus de détails.
        """, .spanish: """
        El Servicio puede utilizar:
        • Ubicación (GPS): distancia, velocidad, ritmo, ruta, mareas, clima, SOS y adjunto opcional en consultas.
        • Bluetooth: métricas de Concept2 PM5 y sensores cardíacos BLE estándar.
        • NFC: asistencia de emparejamiento por proximidad.
        • Sensores de movimiento: detección de SPM y giros.
        • Hora, dispositivo y ajustes (nombre, peso, RPE, notas, tripulación).
        • Autenticación web y formulario de consulta (incluido correo opcional).
        Consulta la Política de privacidad para más detalles.
        """, .italian: """
        Il Servizio può acquisire e utilizzare:
        • Posizione (GPS): distanza, velocità, passo, percorso, maree, meteo, SOS e allegato facoltativo per richieste.
        • Bluetooth: metriche Concept2 PM5 e sensori cardiaci BLE standard.
        • NFC: abbinamento ravvicinato.
        • Sensori di movimento: rilevamento SPM e virate.
        • Ora, dispositivo e impostazioni (nome, peso, RPE, note, equipaggio).
        • Autenticazione web e modulo di contatto (email facoltativa inclusa).
        Per i dettagli consulta l'Informativa sulla privacy.
        """, .chineseSimplified: """
        本服务可能获取并使用以下信息：
        • 位置信息（GPS）：距离、速度、配速与轨迹记录，潮汐与天气查询，SOS 及反馈可选附带位置。
        • 蓝牙：Concept2 PM5 及标准 BLE 心率传感器的训练与心率数据。
        • NFC：辅助兼容测功仪近距离配对。
        • 运动传感器：水上桨频（SPM）与转向检测。
        • 时间、设备信息及用户设置（显示名称、体重、RPE、备注、艇员配置等）。
        • 网页认证与反馈表单输入内容（含可选邮箱）。
        详情请参阅隐私政策。
        """, .korean: """
        본 서비스는 다음 정보를 수집·이용할 수 있습니다:
        • 위치 정보(GPS): 거리·속도·페이스·경로 기록, 조류·날씨 조회, SOS 및 문의 시 선택적 첨부.
        • Bluetooth: Concept2 PM5 및 표준 BLE 심박 센서 데이터.
        • NFC: 호환 에르고미터 근접 연결 보조.
        • 모션 센서: 수상 SPM 및 선회 감지.
        • 시각, 기기 정보 및 사용자 설정(이름, 체중, RPE, 메모, 크루 정보 등).
        • 웹 인증 및 문의 양식 입력 내용(선택적 이메일 포함).
        세부 사항은 개인정보처리방침을 따릅니다.
        """],
        "Term_5_Title": [
            .japanese: "5. 位置情報の取り扱い",
            .english: "5. Handling of Location Data",
            .german: "5. Umgang mit Standortdaten",
            .french: "5. Traitement des données de localisation",
            .spanish: "5. Tratamiento de los datos de ubicación",
            .italian: "5. Trattamento dei dati di posizione",
            .chineseSimplified: "5. 位置信息的处理",
            .korean: "5. 위치 정보의 처리"
        ],
        "Term_5_Content": [.japanese: """
        本アプリは、練習距離・速度・経路の記録、潮汐・天気情報の取得、SOS機能および任意のお問い合わせ添付を目的として、ユーザーが端末設定で許可した場合に限り位置情報（GPS）を利用します。
        通常の個人利用で記録されたGPS軌跡は端末内および個人のiCloud領域に保存されます。天気予報の取得、チーム同期での共有、またはユーザーが任意で選択したお問い合わせ添付・SOS送信を行う場合を除き、開発者や第三者へ送信されることはありません。端末の設定からいつでも利用を停止できます。
        """, .english: """
        The App uses location data (GPS) only when permitted in device settings, for recording distance, speed, and route, fetching tide and weather info, SOS alerts, and optional inquiry attachments.
        GPS routes recorded for personal use stay on your device and personal iCloud. Except for weather lookups, team synchronization, or explicit SOS/inquiry submissions, location data is never sent to the developer or third parties. You can disable access anytime in device settings.
        """, .german: """
        Standortdaten (GPS) werden nur bei Erlaubnis in den Geräteeinstellungen für Trainingserfassung, Gezeiten, Wetter, SOS und optionale Support-Anhänge genutzt.
        GPS-Routen der Einzelnutzung verbleiben auf Ihrem Gerät und in Ihrer iCloud. Außer beim Wetterabruf, bei Teamsynchronisation sowie bei SOS- oder Support-Anfragen erfolgt keine Übertragung an den Entwickler oder Dritte.
        """, .french: """
        L'Application utilise le GPS uniquement avec votre autorisation système pour enregistrer vos séances, consulter marées et météo, envoyer un SOS ou joindre la position à une demande.
        Les tracés personnels restent sur votre appareil et votre iCloud. Hormis pour la météo, la synchro d'équipe, les SOS ou les demandes de support validées, rien n'est envoyé à des tiers.
        """, .spanish: """
        La Aplicación usa GPS solo si lo autorizas en ajustes para registrar entrenamientos, consultar mareas y clima, enviar SOS o adjuntarlo a consultas.
        Las rutas de uso personal permanecen en tu dispositivo e iCloud. Salvo al consultar el clima, sincronizar equipos o enviar SOS/consultas, no se transmiten al desarrollador ni a terceros.
        """, .italian: """
        L'App utilizza il GPS solo previo consenso per registrare sessioni, maree, meteo, SOS e allegati di contatto facoltativi.
        I percorsi personali restano su dispositivo e iCloud. Salvo meteo, sincronizzazione di team o invio esplicito di SOS/richieste, i dati non vengono inviati allo sviluppatore o a terzi.
        """, .chineseSimplified: """
        本应用仅在用户于设备设置中允许时使用位置信息（GPS），用于记录距离、速度与轨迹，查询潮汐和天气，发送 SOS 及反馈可选附加位置。
        个人使用记录的 GPS 轨迹保存在设备本地与个人 iCloud 中。除获取天气、团队同步共享或用户主动触发的 SOS/反馈外，不会发送给开发者或第三方。您可随时在系统设置中关闭。
        """, .korean: """
        본 앱은 기기 설정에서 허용한 경우에 한하여 훈련 기록, 조류·날씨 조회, SOS 및 선택적 문의 첨부를 위해 위치 정보(GPS)를 이용합니다.
        개인 이용 시 기록된 GPS 경로는 기기와 개인 iCloud에 저장되며 날씨 조회, 팀 동기화, 명시적 SOS/문의 전송 외에는 개발자나 제3자에게 전송되지 않습니다.
        """],
        "Term_6_Title": [
            .japanese: "6. データの保存・同期・サブスクリプション",
            .english: "6. Data Storage, Synchronization, and Subscriptions",
            .german: "6. Datenspeicherung, Synchronisation und Abonnements",
            .french: "6. Stockage, synchronisation et abonnements",
            .spanish: "6. Almacenamiento, sincronización y suscripciones",
            .italian: "6. Archiviazione, sincronizzazione e abbonamenti",
            .chineseSimplified: "6. 数据保存、同步与订阅",
            .korean: "6. 데이터 저장, 동기화 및 구독"
        ],
        "Term_6_Content": [.japanese: """
        練習記録データは原則として端末内に保存されます。機種変更等で消失する可能性がありますが、iCloudバックアップまたはチーム同期により保持可能です。データの消失・破損について当方は責任を負いません。

        [6.1 チーム管理機能およびWebポータル]
        Team以上のプランでは、チーム同期を有効にしたユーザーの記録（表示名、ユーザーID、数値統計、心拍数、体重、RPE、メモ、タグ、クルー情報、気象/潮汐スナップショット、間引きされたGPS航跡データ、フィードバック、課題、および招待されたWebコーチのメールアドレス等）がCloudflare D1へ保存され、チーム内で共有されます。
        プラン解約またはダウングレード後は、契約終了日から原則30日間の猶予後にアーカイブ化または超過メンバー・枠の自動整理が行われます。設定からサーバーアカウントと共有データの削除も可能です。

        [6.2 iCloudバックアップ]
        個人のワークアウト記録（GPS軌跡含む）は任意で自身のiCloud Driveへバックアップでき、開発者はアクセスできません。

        [6.3 サブスクリプション]
        有料プラン（Pro / Manager / Team / MAX）はApp Storeの自動更新サブスクリプション（StoreKit 2）で提供され、解約しない限り期間終了の24時間前までに自動更新されます。購入・返金はAppleの規定およびApple標準EULAに従います。
        """, .english: """
        Workout records are stored locally by default. Data may be lost upon device changes or deletion, though iCloud backup or team synchronization can preserve records. We are not liable for data loss or corruption.

        [6.1 Team Management and Web Portal]
        On Team and MAX plans, when team sync is enabled, records (display name, user ID, stats, heart rate, weight, RPE, notes, tags, crew info, weather/tide snapshots, downsampled GPS routes, feedback, assignments, and invited Web Coach emails) are saved to Cloudflare D1 and shared within the team.
        After cancellation or downgrade, following a 30-day grace period, teams may enter a read-only archive state or excess members/seats may be automatically removed. You can delete your server account and shared data from Settings.

        [6.2 iCloud Backup]
        Personal workout records (including GPS routes) can optionally be backed up to your iCloud Drive; the developer cannot access them.

        [6.3 Subscriptions]
        Paid plans (Pro, Manager, Team, MAX) are auto-renewable App Store subscriptions (StoreKit 2), renewing automatically unless canceled at least 24 hours before period end. Purchases and refunds are governed by Apple terms and Apple's Standard EULA.
        """, .german: """
        Trainingsdaten werden standardmäßig lokal gespeichert und können über iCloud oder Teamsynchronisation gesichert werden. Für Datenverlust haften wir nicht.

        [6.1 Teamverwaltung und Web-Portal]
        Ab dem Team-Tarif werden bei aktivierter Synchronisation Trainingsdaten (Name, ID, Statistiken, Herzfrequenz, Gewicht, RPE, Notizen, Crew, Wetter/Gezeiten, reduzierte GPS-Routen, Feedback, Aufgaben und Web-Trainer-E-Mails) auf Cloudflare D1 gespeichert und im Team geteilt.
        Nach Kündigung oder Herabstufung folgt nach 30 Tagen Übergangsfrist ggf. eine Archivierung oder Bereinigung überzähliger Mitglieder. Konto und geteilte Daten können in den Einstellungen gelöscht werden.

        [6.2 iCloud-Backup]
        Persönliche Daten inklusive GPS-Routen lassen sich in Ihrem iCloud Drive sichern (kein Entwicklerzugriff).

        [6.3 Abonnements]
        Bezahlpläne (Pro, Manager, Team, MAX) verlängern sich über StoreKit 2 automatisch, sofern nicht 24 Stunden vor Ablauf gekündigt wird. Es gelten die Apple-Bedingungen und die Apple Standard-EULA.
        """, .french: """
        Les séances sont enregistrées localement et peuvent être conservées via iCloud ou la synchronisation d'équipe. Nous déclinons toute responsabilité en cas de perte.

        [6.1 Gestion d'équipe et Portail Web]
        Avec Team ou MAX, les données synchronisées (nom, ID, statistiques, fréquence cardiaque, poids, RPE, notes, équipage, météo/marée, tracés GPS simplifiés, retours, tâches et e-mails des coachs Web) sont stockées sur Cloudflare D1 et partagées dans l'équipe.
        En cas de résiliation ou rétrogradation, après un délai de grâce de 30 jours, l'équipe peut passer en archive en lecture seule ou voir les membres excédentaires supprimés. Vous pouvez supprimer votre compte serveur dans les Réglages.

        [6.2 Sauvegarde iCloud]
        Vos séances personnelles (tracés GPS inclus) peuvent être sauvegardées sur votre iCloud Drive sans accès du développeur.

        [6.3 Abonnements]
        Les forfaits payants (Pro, Manager, Team, MAX) sont renouvelés automatiquement via StoreKit 2 sauf annulation 24 h avant l'échéance, selon les conditions et l'EULA standard d'Apple.
        """, .spanish: """
        Los registros se guardan localmente y pueden respaldarse mediante iCloud o sincronización de equipo. No somos responsables de pérdidas de datos.

        [6.1 Gestión de equipos y Portal Web]
        En los planes Team y MAX, al activar la sincronización, los datos (nombre, ID, estadísticas, frecuencia cardíaca, peso, RPE, notas, tripulación, clima/mareas, rutas GPS simplificadas, comentarios, tareas y correos de entrenadores web) se guardan en Cloudflare D1 y se comparten en el equipo.
        Tras cancelar o degradar, después de 30 días de gracia, el equipo puede pasar a solo lectura o eliminarse miembros excedentes. Puedes borrar tu cuenta del servidor en Ajustes.

        [6.2 Copia en iCloud]
        Tus registros personales (incluidas rutas GPS) pueden guardarse en tu iCloud Drive sin acceso del desarrollador.

        [6.3 Suscripciones]
        Los planes (Pro, Manager, Team, MAX) se renuevan automáticamente mediante StoreKit 2 salvo cancelación 24 h antes del vencimiento, bajo los términos y el EULA estándar de Apple.
        """, .italian: """
        I dati sono salvati localmente e possono essere conservati tramite iCloud o sincronizzazione di team. Non rispondiamo di eventuali perdite.

        [6.1 Gestione team e Portale Web]
        Con i piani Team e MAX, i dati sincronizzati (nome, ID, statistiche, frequenza cardiaca, peso, RPE, note, equipaggio, meteo/marea, percorsi GPS ridotti, feedback, obiettivi ed email dei coach web) sono archiviati su Cloudflare D1 e condivisi nel team.
        Dopo disdetta o downgrade, trascorsi 30 giorni di grazia, il team può passare in sola lettura o rimuovere i membri in eccesso. Puoi eliminare il tuo account server dalle Impostazioni.

        [6.2 Backup iCloud]
        I dati personali (percorsi GPS inclusi) possono essere salvati su iCloud Drive senza accesso da parte dello sviluppatore.

        [6.3 Abbonamenti]
        I piani (Pro, Manager, Team, MAX) si rinnovano automaticamente tramite StoreKit 2 salvo disdetta 24 ore prima della scadenza, secondo i termini Apple e l'EULA standard Apple.
        """, .chineseSimplified: """
        训练记录默认保存在设备本地，可通过 iCloud 备份或团队同步保留数据。对于数据丢失或损坏，开发方不承担责任。

        [6.1 团队管理与网页门户]
        Team 及 MAX 方案开启同步后，数据（显示名、用户 ID、数值统计、心率、体重、RPE、备注、标签、艇员配置、天气/潮汐快照、抽稀 GPS 轨迹、反馈、任务及网页教练邮箱等）将保存至 Cloudflare D1 并在团队内共享。
        取消或降级方案后，自到期起通常经 30 天宽限期，团队可能转为只读归档或自动清理超额成员。用户可在设置中删除服务器账号与共享数据。

        [6.2 iCloud 备份]
        个人记录（含 GPS 轨迹）可备份至个人 iCloud Drive，开发者无法访问。

        [6.3 订阅服务]
        付费方案（Pro、Manager、Team、MAX）通过 App Store（StoreKit 2）自动续订，除非在到期前至少 24 小时取消。购买与退款适用 Apple 条款及标准 EULA。
        """, .korean: """
        훈련 기록은 기본적으로 기기에 저장되며 iCloud 백업 또는 팀 동기화로 보존할 수 있습니다. 데이터 소실에 대해 당사는 책임을 지지 않습니다.

        [6.1 팀 관리 및 웹 포털]
        Team·MAX 요금제에서 동기화를 켜면 기록(이름, ID, 수치 통계, 심박수, 체중, RPE, 메모, 크루, 날씨/조류 스냅샷, 간추린 GPS 경로, 피드백, 과제, 웹 코치 이메일 등)이 Cloudflare D1에 저장되어 팀 내 공유됩니다.
        해지 또는 하향 조정 시 만료 후 원칙적으로 30일 유예 기간 뒤 읽기 전용 전환 또는 초과 멤버 정리가 이루어집니다. 설정에서 서버 계정·공유 데이터를 삭제할 수 있습니다.

        [6.2 iCloud 백업]
        개인 기록(GPS 경로 포함)은 개인 iCloud Drive에 백업할 수 있으며 개발자는 접근할 수 없습니다.

        [6.3 구독 안내]
        유료 요금제(Pro, Manager, Team, MAX)는 StoreKit 2를 통해 기간 종료 24시간 전까지 해지하지 않으면 자동 갱신되며 Apple 약관 및 표준 EULA가 적용됩니다.
        """],
        "Term_7_Title": [
            .japanese: "7. 禁止事項",
            .english: "7. Prohibited Conduct",
            .german: "7. Unzulässige Handlungen",
            .french: "7. Comportements interdits",
            .spanish: "7. Conductas prohibidas",
            .italian: "7. Comportamenti vietati",
            .chineseSimplified: "7. 禁止行为",
            .korean: "7. 금지 사항"
        ],
        "Term_7_Content": [.japanese: """
        ユーザーは、本サービスの利用に際し以下の行為を行ってはなりません。
        • 本サービスの目的とは異なった利用
        • 他者の権利・プライバシー・安全を侵害する行為
        • 法令または公序良俗に反する行為
        • 本サービスの運営・サーバー・ネットワークを妨害し、過度な負荷を与える行為
        • 不正アクセス、認証情報の不正利用、他チームデータの無断取得を試みる行為
        • 本アプリの解析、改変、リバースエンジニアリング、または公開ソースコードの無断複製・再配布・類似アプリの作成等、ライセンス条件に反する行為
        """, .english: """
        Users must not engage in the following conduct:
        • Using the Service for unintended purposes
        • Infringing upon the rights, privacy, or safety of others
        • Violating applicable laws or public order
        • Interfering with operations or overloading servers/networks
        • Attempting unauthorized access, credential misuse, or retrieval of other teams' data
        • Reverse-engineering the App, or reproducing, redistributing, or creating derivative apps from the published source code against its license terms
        """, .german: """
        Untersagt sind insbesondere:
        • Zweckentfremdete Nutzung
        • Verletzung von Rechten, Privatsphäre oder Sicherheit Dritter
        • Gesetzes- oder Sittenverstöße
        • Störung des Betriebs oder Überlastung von Servern
        • Unbefugter Zugriff oder Abruf fremder Teamdaten
        • Reverse Engineering sowie lizenzwidrige Vervielfältigung, Weiterverbreitung oder Erstellung abgeleiteter Apps aus dem Quellcode
        """, .french: """
        Il est interdit de :
        • Détourner le Service de son objet
        • Porter atteinte aux droits, à la vie privée ou à la sécurité d'autrui
        • Enfreindre la loi ou l'ordre public
        • Perturber le fonctionnement ou surcharger les serveurs
        • Tenter un accès non autorisé ou consulter les données d'une autre équipe
        • Décompiler l'Application ou reproduire/redistribuer/dériver le code source publié hors licence
        """, .spanish: """
        Queda prohibido:
        • Usar el Servicio con fines distintos a los previstos
        • Vulnerar derechos, privacidad o seguridad de terceros
        • Infringir leyes o el orden público
        • Interferir en la operación o sobrecargar servidores
        • Intentar accesos no autorizados o consultar datos de otros equipos
        • Realizar ingeniería inversa o reproducir, redistribuir o crear apps derivadas del código fuente incumpliendo su licencia
        """, .italian: """
        È vietato:
        • Usare il Servizio per scopi impropri
        • Violare diritti, privacy o sicurezza altrui
        • Violare leggi o ordine pubblico
        • Interferire con il servizio o sovraccaricare i server
        • Tentare accessi non autorizzati o acquisire dati di altri team
        • Decompilare l'App o riprodurre, ridistribuire o creare app derivate dal codice sorgente violando la licenza
        """, .chineseSimplified: """
        用户不得从事以下行为：
        • 将本服务用于与原定目的不符的用途
        • 侵害他人合法权益、隐私或安全
        • 违反法律法规或公序良俗
        • 妨碍运营或对服务器/网络施加过度负荷
        • 尝试未授权访问或擅自获取其他团队数据
        • 对应用进行逆向工程，或违反许可擅自复制、再分发公开源码及制作类似应用
        """, .korean: """
        사용자는 다음 행위를 해서는 안 됩니다:
        • 서비스 목적 외 사용
        • 타인의 권리·프라이버시·안전 침해
        • 법령 또는 공서양속 위반
        • 서비스 운영 방해 또는 서버 과부하 유발
        • 무단 접근 또는 타 팀 데이터 무단 취득 시도
        • 앱 역설계 및 라이선스를 위반한 공개 소스 코드의 무단 복제·재배포·유사 앱 제작
        """],
        "Term_8_Title": [
            .japanese: "8. 免責事項",
            .english: "8. Disclaimers",
            .german: "8. Haftungsausschluss",
            .french: "8. Exclusion de responsabilité",
            .spanish: "8. Exención de responsabilidad",
            .italian: "8. Esclusione di responsabilità",
            .chineseSimplified: "8. 免责声明",
            .korean: "8. 면책 조항"
        ],
        "Term_8_Content": [.japanese: """
        本サービスの利用はユーザー自身の責任で行われ、計測値・計算結果・表示内容の正確性・完全性・有用性を保証せず、生じたいかなる損害についても責任を負いません。
        • SOS機能：緊急連絡先登録時のみ利用可能。1.5秒長押し後のSMS送信で位置・名前・バッテリー・時刻を送信します。警察・消防等への緊急通報を代替するものではなく、遅延・未作動・未達の責任を負いません。
        • レースでの使用：通信機器持ち込み規則に抵触する可能性があるため、公式レースでは競技規則準拠のレート計をご使用ください。
        • 気象・潮汐情報：外部公開APIに基づく参考情報であり、出艇可否等は現地状況を確認の上、自己責任で判断してください。
        """, .english: """
        Use of the Service is at your own risk. We make no warranties regarding accuracy, completeness, or usefulness, and assume no liability for any damages.
        • SOS Feature: Requires emergency contact setup. Holding for 1.5s and sending SMS transmits location, name, battery, and time. It is auxiliary and does not replace emergency services; we are not liable for delays, failures, or missed messages.
        • Official Races: Carrying a smartphone may violate communication device rules; use a rule-compliant meter in official regattas.
        • Weather & Tide: Forecast data from public APIs is for reference only; verify local conditions at your own responsibility.
        """, .german: """
        Die Nutzung erfolgt auf eigene Gefahr ohne Gewähr für Richtigkeit oder Vollständigkeit und ohne Haftung für Schäden.
        • SOS-Funktion: Erfordert Notfallkontakt; 1,5 Sek. halten sendet Position, Name, Akku und Zeit per SMS. Ersetzt keinen Notruf; keine Haftung bei Verzögerung oder Ausfall.
        • Wettkämpfe: Smartphones können gegen Regattaregeln verstoßen; nutzen Sie zugelassene Messgeräte.
        • Wetter & Gezeiten: API-Vorhersagen sind unverbindliche Richtwerte; prüfen Sie stets die Lage vor Ort.
        """, .french: """
        Utilisation à vos propres risques sans garantie d'exactitude ni responsabilité pour tout dommage.
        • Fonction SOS : nécessite un contact d'urgence ; un appui de 1,5 s envoie position, nom, batterie et heure par SMS. Ne remplace pas les secours officiels ; aucune responsabilité en cas de retard ou d'échec.
        • Régates officielles : un smartphone peut enfreindre le règlement ; utilisez un appareil homologué.
        • Météo et marées : données indicatives issues d'API publiques ; vérifiez toujours les conditions locales.
        """, .spanish: """
        El uso es bajo tu responsabilidad, sin garantías de exactitud ni responsabilidad por daños.
        • Función SOS: requiere contacto de emergencia; mantener 1,5 s envía ubicación, nombre, batería y hora por SMS. No sustituye a emergencias oficiales; sin responsabilidad por retrasos o fallos.
        • Regatas oficiales: el uso de un móvil puede infringir normas; utiliza medidores homologados.
        • Clima y mareas: datos referenciales de API públicas; verifica siempre las condiciones locales.
        """, .italian: """
        L'uso avviene a proprio rischio, senza garanzie di accuratezza né responsabilità per danni.
        • Funzione SOS: richiede contatto di emergenza; premendo 1,5 s invia posizione, nome, batteria e ora via SMS. Non sostituisce i soccorsi ufficiali; nessuna responsabilità per ritardi o mancati invii.
        • Regate ufficiali: portare uno smartphone può violare i regolamenti; usa strumenti conformi.
        • Meteo e maree: dati indicativi da API pubbliche; verifica sempre le condizioni reali sul posto.
        """, .chineseSimplified: """
        使用本服务风险自负，我们不对测量与计算结果的准确性或有用性作保证，也不承担任何损害责任。
        • SOS 功能：需先设置紧急联系人，长按 1.5 秒发送包含位置、姓名、电量及时间的短信。仅为辅助工具，不能替代官方报警，不承担延迟或未送达责任。
        • 正式比赛：携带手机可能违反通讯设备规定，比赛请使用合规设备。
        • 天气与潮汐：源自外部公开 API 仅供参考，请确认现场情况后自行判断出艇。
        """, .korean: """
        서비스 이용은 본인 책임이며 정확성·완전성을 보증하지 않고 어떠한 손해에도 책임을 지지 않습니다.
        • SOS 기능: 긴급 연락처 설정 시 이용 가능하며 1.5초 길게 눌러 SMS로 위치·이름·배터리·시각을 전송합니다. 공식 긴급 신고를 대체하지 않으며 지연·미작동 책임을 지지 않습니다.
        • 공식 경기: 스마트폰 지참이 규정 위반이 될 수 있으므로 규격 기기를 사용하십시오.
        • 날씨·조류: 외부 공개 API 기반 참고 정보이므로 현장 확인 후 본인 책임으로 판단하십시오.
        """],
        "Term_9_Title": [
            .japanese: "9. サービス内容の変更・終了",
            .english: "9. Changes to and Termination of Service",
            .german: "9. Änderung und Einstellung des Dienstes",
            .french: "9. Modification et arrêt du service",
            .spanish: "9. Modificación y finalización del servicio",
            .italian: "9. Modifiche e cessazione del servizio",
            .chineseSimplified: "9. 服务内容的变更与终止",
            .korean: "9. 서비스 내용 변경 및 종료"
        ],
        "Term_9_Content": [.japanese: """
        開発者はユーザーへの事前通知なく、本サービスの内容を変更または提供を終了することがあります。
        """, .english: """
        The developer reserves the right to modify the content of the Service or discontinue its provision at any time without prior notice to users.
        """, .german: """
        Der Entwickler kann den Dienst jederzeit ohne vorherige Ankündigung ändern oder einstellen.
        """, .french: """
        Le développeur peut modifier ou interrompre le Service à tout moment sans préavis.
        """, .spanish: """
        El desarrollador puede modificar o finalizar el Servicio en cualquier momento sin previo aviso.
        """, .italian: """
        Lo sviluppatore può modificare o interrompere il Servizio in qualsiasi momento senza preavviso.
        """, .chineseSimplified: """
        开发者可在不事先通知用户的情况下变更本服务内容或终止提供服务。
        """, .korean: """
        개발자는 사전 통지 없이 본 서비스 내용을 변경하거나 제공을 종료할 수 있습니다.
        """],
        "Term_10_Title": [
            .japanese: "10. 規約の変更",
            .english: "10. Modification of Terms",
            .german: "10. Änderungen der Nutzungsbedingungen",
            .french: "10. Modification des conditions",
            .spanish: "10. Cambios en los términos",
            .italian: "10. Modifiche ai termini",
            .chineseSimplified: "10. 条款的变更",
            .korean: "10. 약관의 변경"
        ],
        "Term_10_Content": [.japanese: """
        本規約は、必要に応じて変更されることがあります。変更後の規約は、本アプリ内またはサポートページ等で周知された時点から効力を生じます。
        """, .english: """
        These Terms may be revised when necessary. Revised Terms take effect from the time they are announced within the App, on the support site, or by other appropriate means.
        """, .german: """
        Diese Bedingungen können bei Bedarf geändert werden und treten mit der Bekanntgabe in der App oder auf der Support-Seite in Kraft.
        """, .french: """
        Ces Conditions peuvent être révisées et prennent effet dès leur publication dans l'Application ou sur le site d'assistance.
        """, .spanish: """
        Estos Términos pueden modificarse cuando sea necesario y entran en vigor al anunciarse en la app o página de soporte.
        """, .italian: """
        I presenti Termini possono essere aggiornati ed entrano in vigore dalla pubblicazione nell'App o sul sito di supporto.
        """, .chineseSimplified: """
        本条款可根据需要进行修订，自在本应用内或支持页面公告之时起生效。
        """, .korean: """
        본 약관은 필요 시 변경될 수 있으며 앱 또는 지원 페이지를 통해 공지된 시점부터 효력이 발생합니다.
        """],
        "Term_11_Title": [
            .japanese: "11. 準拠法・裁判管轄",
            .english: "11. Governing Law and Jurisdiction",
            .german: "11. Anwendbares Recht und Gerichtsstand",
            .french: "11. Droit applicable et juridiction",
            .spanish: "11. Ley aplicable y jurisdicción",
            .italian: "11. Legge applicabile e foro competente",
            .chineseSimplified: "11. 适用法律与管辖法院",
            .korean: "11. 준거법 및 재판 관할"
        ],
        "Term_11_Content": [.japanese: """
        本規約の解釈にあたっては、日本法を準拠法とします。本サービスに関して紛争が生じた場合には、当方の所在地を管轄する裁判所を専属的合意管轄とします。
        """, .english: """
        These Terms shall be governed by and construed in accordance with the laws of Japan. Any dispute arising in connection with the Service shall be subject to the exclusive jurisdiction of the court having jurisdiction over the developer's place of residence.
        """, .german: """
        Es gilt japanisches Recht. Ausschließlicher Gerichtsstand ist das Gericht am Wohnsitz des Entwicklers.
        """, .french: """
        Les présentes Conditions sont régies par le droit japonais, sous la compétence exclusive du tribunal du domicile du développeur.
        """, .spanish: """
        Estos Términos se rigen por las leyes de Japón bajo la jurisdicción exclusiva del tribunal del domicilio del desarrollador.
        """, .italian: """
        I presenti Termini sono regolati dalla legge giapponese con foro esclusivo del domicilio dello sviluppatore.
        """, .chineseSimplified: """
        本条款以日本法律为准据法，相关争议以开发方所在地管辖法院为专属合意管辖法院。
        """, .korean: """
        본 약관은 일본법을 준거법으로 하며 분쟁 시 개발자 소재지 관할 법원을 전속 합의 관할로 합니다.
        """],
        
        // MARK: - Splash View
        "Navigate Your Performance": [.japanese: "Navigate Your Performance", .english: "Navigate Your Performance"],
        
        // MARK: - PM5 Manager View
        "Bluetooth ON": [.japanese: "Bluetooth ON", .english: "Bluetooth ON", .german: "Bluetooth AN", .french: "Bluetooth activé", .spanish: "Bluetooth activado", .italian: "Bluetooth attivo", .chineseSimplified: "蓝牙开", .korean: "블루투스 켜짐"],
        "Bluetooth OFF": [.japanese: "Bluetooth OFF", .english: "Bluetooth OFF", .german: "Bluetooth AUS", .french: "Bluetooth désactivé", .spanish: "Bluetooth desactivado", .italian: "Bluetooth disattivo", .chineseSimplified: "蓝牙关", .korean: "블루투스 꺼짐"],
        "Scanning PM5": [.japanese: "PM5をスキャン", .english: "Scan PM5", .german: "PM5 scannen", .french: "Scanner PM5", .spanish: "Escanear PM5", .italian: "Scansione PM5", .chineseSimplified: "扫描PM5", .korean: "PM5 스캔"],
        "Stop Scan": [.japanese: "スキャン停止", .english: "Stop Scan", .german: "Scan stoppen", .french: "Arrêter scan", .spanish: "Detener escaneo", .italian: "Ferma scansione", .chineseSimplified: "停止扫描", .korean: "스캔 중지"],
        "Discovered PM5": [.japanese: "検出済みのPM5", .english: "Discovered PM5", .german: "Gefundene PM5", .french: "PM5 détectés", .spanish: "PM5 detectados", .italian: "PM5 rilevati", .chineseSimplified: "已发现的PM5", .korean: "검출된 PM5"],
        "Connecting...": [.japanese: "接続中...", .english: "Connecting...", .german: "Verbinde...", .french: "Connexion...", .spanish: "Conectando...", .italian: "Connessione...", .chineseSimplified: "连接中...", .korean: "연결 중..."],
        "Add": [.japanese: "追加", .english: "Add", .german: "Hinzufügen", .french: "Ajouter", .spanish: "Agregar", .italian: "Aggiungi", .chineseSimplified: "添加", .korean: "추가"],
        "Connected PM5": [.japanese: "追加済みPM5", .english: "Registered PM5", .german: "Registriertes PM5", .french: "PM5 enregistré", .spanish: "PM5 registrado", .italian: "PM5 registrato", .chineseSimplified: "已添加的PM5", .korean: "등록된 PM5"],
        "Add PM5 Message": [.japanese: "PM5を追加してください", .english: "Please add PM5", .german: "Bitte PM5 hinzufügen", .french: "Veuillez ajouter PM5", .spanish: "Por favor agregue PM5", .italian: "Aggiungere PM5", .chineseSimplified: "请添加PM5", .korean: "PM5를 추가하세요"],
        "Connected": [.japanese: "接続済み", .english: "Connected", .german: "Verbunden", .french: "Connecté", .spanish: "Conectado", .italian: "Connesso", .chineseSimplified: "已连接", .korean: "연결됨"],
        "Delete": [.japanese: "削除", .english: "Remove", .german: "Entfernen", .french: "Supprimer", .spanish: "Eliminar", .italian: "Rimuovi", .chineseSimplified: "删除", .korean: "삭제"],
        "Next": [.japanese: "次へ", .english: "Next", .german: "Weiter", .french: "Suivant", .spanish: "Siguiente", .italian: "Avanti", .chineseSimplified: "下一步", .korean: "다음"],
        "PM5 Manager": [.japanese: "複数PM5制御", .english: "Multi-PM5 Control", .german: "Multi-PM5-Steuerung", .french: "Contrôle multi-PM5", .spanish: "Control multi-PM5", .italian: "Controllo multi-PM5", .chineseSimplified: "多台PM5控制", .korean: "다중 PM5 제어"],
        "Sending CSAFE...": [.japanese: "CSAFEコマンド送信中...", .english: "Sending CSAFE Commands...", .german: "Sende CSAFE...", .french: "Envoi CSAFE...", .spanish: "Enviando CSAFE...", .italian: "Invio CSAFE...", .chineseSimplified: "发送CSAFE命令...", .korean: "CSAFE 전송 중..."],
        "Reconnecting": [.japanese: "再接続中...", .english: "Reconnecting...", .german: "Wiederverbinden...", .french: "Reconnexion...", .spanish: "Reconectando...", .italian: "Riconnessione...", .chineseSimplified: "重新连接中...", .korean: "재연결 중..."],
        "Dashboard": [.japanese: "ダッシュボード", .english: "Dashboard", .german: "Dashboard", .french: "Tableau de bord", .spanish: "Panel", .italian: "Dashboard", .chineseSimplified: "仪表板", .korean: "대시보드"],
        "Race View": [.japanese: "レースビュー", .english: "Race View", .german: "Rennansicht", .french: "Vue course", .spanish: "Vista carrera", .italian: "Vista gara", .chineseSimplified: "竞赛视图", .korean: "레이스 뷰"],
        "Target Distance": [.japanese: "目標距離", .english: "Target Distance", .german: "Zieldistanz", .french: "Distance cible", .spanish: "Distancia objetivo", .italian: "Distanza target", .chineseSimplified: "目标距离", .korean: "목표 거리"],
        "Target Time": [.japanese: "目標時間", .english: "Target Time", .german: "Zielzeit", .french: "Temps cible", .spanish: "Tiempo objetivo", .italian: "Tempo target", .chineseSimplified: "目标时间", .korean: "목표 시간"],
        "Target Calories": [.japanese: "目標カロリー", .english: "Target Calories", .german: "Zielkalorien", .french: "Calories cibles", .spanish: "Calorías objetivo", .italian: "Calorie target", .chineseSimplified: "目标卡路里", .korean: "목표 칼로리"],
        "Elapsed": [.japanese: "経過時間", .english: "Elapsed", .german: "Abgelaufen", .french: "Écoulé", .spanish: "Transcurrido", .italian: "Trascorso", .chineseSimplified: "已用时间", .korean: "경과 시간"],
        "Active": [.japanese: "接続中", .english: "Active", .german: "Aktiv", .french: "Actif", .spanish: "Activo", .italian: "Attivo", .chineseSimplified: "活跃", .korean: "활성"],
        "Repeat": [.japanese: "もう一度", .english: "Repeat", .german: "Wiederholen", .french: "Répéter", .spanish: "Repetir", .italian: "Ripeti", .chineseSimplified: "再次", .korean: "반복"],
        "Repeat Workout": [.japanese: "ワークアウトを繰り返す", .english: "Repeat Workout", .german: "Training wiederholen", .french: "Répéter l'entraîn.", .spanish: "Repetir entrenamiento", .italian: "Ripeti allenamento", .chineseSimplified: "重复训练", .korean: "운동 반복"],
        "Save and Repeat": [.japanese: "保存してもう一度", .english: "Save and Repeat", .german: "Speichern & wiederholen", .french: "Enregistrer et répéter", .spanish: "Guardar y repetir", .italian: "Salva e ripeti", .chineseSimplified: "保存并重复", .korean: "저장하고 반복"],
        "Discard and Repeat": [.japanese: "破棄してもう一度", .english: "Discard and Repeat", .german: "Verwerfen & wiederholen", .french: "Ignorer et répéter", .spanish: "Descartar y repetir", .italian: "Scarta e ripeti", .chineseSimplified: "丢弃并重复", .korean: "폐기하고 반복"],
        "Would you like to save this workout record?": [.japanese: "このワークアウト記録を保存しますか？", .english: "Would you like to save this workout record?", .german: "Trainingsaufzeichnung speichern?", .french: "Enregistrer cette séance?", .spanish: "¿Guardar este registro?", .italian: "Salvare questo record?", .chineseSimplified: "要保存此训练记录吗？", .korean: "이 운동 기록을 저장하시겠습니까?"],
        "Would you like to save all connected erg records?": [.japanese: "接続中のすべてのエルゴ記録を保存しますか？", .english: "Would you like to save all connected erg records?", .german: "Alle verbundenen Erg-Aufzeichnungen speichern?", .french: "Sauvegarder tous les enregistrements erg?", .spanish: "¿Guardar todos los registros de erg conectados?", .italian: "Salvare tutti i record erg collegati?", .chineseSimplified: "要保存所有连接的测功机记录吗？", .korean: "연결된 모든 에르고 기록을 저장하시겠습니까?"],
        "Change": [.japanese: "変更", .english: "Change", .german: "Ändern", .french: "Modifier", .spanish: "Cambiar", .italian: "Cambia", .chineseSimplified: "更改", .korean: "변경"],
        "Reset Lock": [.japanese: "リセットロック", .english: "Reset Lock", .german: "Sperre zurücksetzen", .french: "Réinitialiser verrou", .spanish: "Restablecer bloqueo", .italian: "Reimposta blocco", .chineseSimplified: "重置锁定", .korean: "잠금 초기화"],
        "Locked. Please press and hold the lock button for 1.5 seconds.": [.japanese: "ロックされています。鍵ボタンを1.5秒間押し続けてください。", .english: "Locked. Press and hold the lock button for 1.5 seconds.", .german: "Gesperrt. Schlosssymbol 1,5 Sek. halten.", .french: "Verrouillé. Maintenez verrou 1,5 sec.", .spanish: "Bloqueado. Mantenga candado 1,5 seg.", .italian: "Bloccato. Tenere premuto lucchetto 1,5 sec.", .chineseSimplified: "已锁定。请长按锁定按钮1.5秒。", .korean: "잠겨 있습니다. 잠금 버튼을 1.5초간 길게 누르세요."],
        
        // MARK: - Practice View
        "Connection Status": [.japanese: "接続ステータス", .english: "Connection Status", .german: "Verbindungsstatus", .french: "Statut connexion", .spanish: "Estado conexión", .italian: "Stato connessione", .chineseSimplified: "连接状态", .korean: "연결 상태"],
        "Connected: RowErg": [.japanese: "接続中: Concept2 RowErg", .english: "Connected: Concept2 RowErg", .german: "Verbunden: Concept2 RowErg", .french: "Connecté: Concept2 RowErg", .spanish: "Conectado: Concept2 RowErg", .italian: "Connesso: Concept2 RowErg", .chineseSimplified: "已连接: Concept2 RowErg", .korean: "연결됨: Concept2 RowErg"],
        "Machine State": [.japanese: "マシン状態:", .english: "Machine State:", .german: "Gerätestatus:", .french: "État machine:", .spanish: "Estado máquina:", .italian: "Stato macchina:", .chineseSimplified: "设备状态:", .korean: "기기 상태:"],
        "Disconnect": [.japanese: "接続解除", .english: "Disconnect", .german: "Trennen", .french: "Déconnecter", .spanish: "Desconectar", .italian: "Disconnetti", .chineseSimplified: "断开连接", .korean: "연결 해제"],
        "NFC Connect": [.japanese: "NFC 接続", .english: "NFC Connect", .german: "NFC Verbinden", .french: "Connexion NFC", .spanish: "Conectar NFC", .italian: "Connetti NFC", .chineseSimplified: "NFC连接", .korean: "NFC 연결"],
        "Discovered Devices": [.japanese: "検出済みデバイス", .english: "Discovered Devices", .german: "Gefundene Geräte", .french: "Appareils détectés", .spanish: "Dispositivos detectados", .italian: "Dispositivi rilevati", .chineseSimplified: "已发现设备", .korean: "검출된 기기"],
        "Live Data": [.japanese: "ライブデータ", .english: "Live Data", .german: "Live-Daten", .french: "Données en direct", .spanish: "Datos en vivo", .italian: "Dati in tempo reale", .chineseSimplified: "实时数据", .korean: "실시간 데이터"],
        "Raw Data details": [.japanese: "生データ詳細", .english: "Raw Data details", .german: "Rohdaten-Details", .french: "Détails données brutes", .spanish: "Detalles datos brutos", .italian: "Dettagli dati grezzi", .chineseSimplified: "原始数据详情", .korean: "원시 데이터 상세"],
        "Manager Mode": [.japanese: "マネージャーモード", .english: "Manager Mode", .german: "Manager-Modus", .french: "Mode manager", .spanish: "Modo manager", .italian: "Modalità manager", .chineseSimplified: "管理员模式", .korean: "매니저 모드"],
        "Multi-PM5 Control": [.japanese: "複数PM5制御", .english: "Multi-PM5 Control", .german: "Multi-PM5-Steuerung", .french: "Contrôle multi-PM5", .spanish: "Control multi-PM5", .italian: "Controllo multi-PM5", .chineseSimplified: "多台PM5控制", .korean: "다중 PM5 제어"],
        "Manager Mode Desc": [.japanese: "複数PM5を接続してワークアウトを一括設定", .english: "Sync workout setup for multiple PM5s", .german: "Mehrere PM5 verbinden und synchronisieren", .french: "Connecter plusieurs PM5 et synchroniser", .spanish: "Conectar múltiples PM5 y sincronizar", .italian: "Connetti più PM5 e sincronizza", .chineseSimplified: "连接多台PM5并批量设置训练", .korean: "여러 PM5 연결 및 일괄 설정"],
        "Research": [.japanese: "リサーチ", .english: "Research", .german: "Forschung", .french: "Recherche", .spanish: "Investigación", .italian: "Ricerca", .chineseSimplified: "研究", .korean: "리서치"],
        
        // MARK: - Workout Setup
        "Other Workouts (Workout List)": [.japanese: "その他のワークアウト（ワークアウト一覧へ）", .english: "Other Workouts (Go to Workout List)", .german: "Andere Trainings (Liste)", .french: "Autres entraîn. (Liste)", .spanish: "Otros entrenamientos (Lista)", .italian: "Altri allenamenti (Lista)", .chineseSimplified: "其他训练（训练列表）", .korean: "다른 운동 (목록)"],
        "Select Workout Type": [.japanese: "ワークアウト種目を選択", .english: "Select Workout Type", .german: "Trainingstyp wählen", .french: "Sélectionner type", .spanish: "Seleccionar tipo", .italian: "Seleziona tipo", .chineseSimplified: "选择训练类型", .korean: "운동 유형 선택"],
        "Single Distance": [.japanese: "単一距離", .english: "Single Distance", .german: "Einzeldistanz", .french: "Distance unique", .spanish: "Distancia única", .italian: "Distanza singola", .chineseSimplified: "单次距离", .korean: "단일 거리"],
        "Single Time": [.japanese: "単一時間", .english: "Single Time", .german: "Einzelzeit", .french: "Temps unique", .spanish: "Tiempo único", .italian: "Tempo singolo", .chineseSimplified: "单次时间", .korean: "단일 시간"],
        "Single Calories": [.japanese: "単一カロリー", .english: "Single Calories", .german: "Einzelkalorien", .french: "Calories unique", .spanish: "Calorías única", .italian: "Calorie singola", .chineseSimplified: "单次卡路里", .korean: "단일 칼로리"],
        "Workout Setup": [.japanese: "ワークアウト設定", .english: "Workout Setup", .german: "Trainingseinstellung", .french: "Config. entraîn.", .spanish: "Configuración entrenamiento", .italian: "Configurazione allenamento", .chineseSimplified: "训练设置", .korean: "운동 설정"],
        "Distance Setup": [.japanese: "距離設定", .english: "Distance Setup", .german: "Distanzeinstellung", .french: "Config. distance", .spanish: "Configuración distancia", .italian: "Configurazione distanza", .chineseSimplified: "距离设置", .korean: "거리 설정"],
        "Time Setup": [.japanese: "時間設定", .english: "Time Setup", .german: "Zeiteinstellung", .french: "Config. temps", .spanish: "Configuración tiempo", .italian: "Configurazione tempo", .chineseSimplified: "时间设置", .korean: "시간 설정"],
        "Fixed Interval": [.japanese: "不変インターバル", .english: "Fixed Interval", .german: "Festes Intervall", .french: "Intervalle fixe", .spanish: "Intervalo fijo", .italian: "Intervallo fisso", .chineseSimplified: "固定间歇", .korean: "고정 인터벌"],
        "Variable Interval": [.japanese: "可変インターバル", .english: "Variable Interval", .german: "Variables Intervall", .french: "Intervalle variable", .spanish: "Intervalo variable", .italian: "Intervallo variabile", .chineseSimplified: "可变间歇", .korean: "가변 인터벌"],
        "Edit Interval": [.japanese: "インターバル編集", .english: "Edit Interval", .german: "Intervall bearbeiten", .french: "Modifier intervalle", .spanish: "Editar intervalo", .italian: "Modifica intervallo", .chineseSimplified: "编辑间歇", .korean: "인터벌 편집"],
        "Add Interval": [.japanese: "+ インターバル追加", .english: "+ Add Interval", .german: "+ Intervall hinzufügen", .french: "+ Ajouter intervalle", .spanish: "+ Agregar intervalo", .italian: "+ Aggiungi intervallo", .chineseSimplified: "+ 添加间歇", .korean: "+ 인터벌 추가"],
        "Add Next Interval": [.japanese: "+ 次のインターバル", .english: "+ Add Next Interval", .german: "+ Nächstes Intervall", .french: "+ Intervalle suivant", .spanish: "+ Siguiente intervalo", .italian: "+ Prossimo intervallo", .chineseSimplified: "+ 下一个间歇", .korean: "+ 다음 인터벌"],
        "Set Distance": [.japanese: "設定距離 (m)", .english: "Set Distance (m)", .german: "Distanz setzen (m)", .french: "Définir distance (m)", .spanish: "Fijar distancia (m)", .italian: "Imposta distanza (m)", .chineseSimplified: "设置距离 (m)", .korean: "거리 설정 (m)"],
        "Distance Range": [.japanese: "※ 対応レンジ: 100m 〜 60,000m", .english: "Range: 100m - 60,000m", .german: "Bereich: 100m - 60.000m", .french: "Plage: 100m - 60 000m", .spanish: "Rango: 100m - 60.000m", .italian: "Intervallo: 100m - 60.000m", .chineseSimplified: "范围: 100m - 60,000m", .korean: "범위: 100m - 60,000m"],
        "Interval Distance": [.japanese: "インターバル距離", .english: "Interval Distance", .german: "Intervalldistanz", .french: "Distance d'intervalle", .spanish: "Distancia intervalo", .italian: "Distanza intervallo", .chineseSimplified: "间歇距离", .korean: "인터벌 거리"],
        "Interval Time": [.japanese: "インターバル時間", .english: "Interval Time", .german: "Intervallzeit", .french: "Temps d'intervalle", .spanish: "Tiempo intervalo", .italian: "Tempo intervallo", .chineseSimplified: "间歇时间", .korean: "인터벌 시간"],
        "Rest Duration (Max 9:55)": [.japanese: "休憩時間 (最大 9:55)", .english: "Rest Duration (Max 9:55)", .german: "Ruhezeit (Max 9:55)", .french: "Repos (Max 9:55)", .spanish: "Descanso (Máx 9:55)", .italian: "Riposo (Max 9:55)", .chineseSimplified: "休息时间 (最多9:55)", .korean: "휴식 시간 (최대 9:55)"],
        "Target Pace": [.japanese: "目標ペース", .english: "Target Pace", .german: "Zielpace", .french: "Allure cible", .spanish: "Ritmo objetivo", .italian: "Passo target", .chineseSimplified: "目标配速", .korean: "목표 페이스"],
        "Send to PM5": [.japanese: "PM5に送信", .english: "Send to PM5", .german: "An PM5 senden", .french: "Envoyer à PM5", .spanish: "Enviar a PM5", .italian: "Invia a PM5", .chineseSimplified: "发送到PM5", .korean: "PM5에 전송"],
        "Send to all PM5s": [.japanese: "全PM5に送信", .english: "Send to all PM5s", .german: "An alle PM5 senden", .french: "Envoyer à tous PM5", .spanish: "Enviar a todos PM5", .italian: "Invia a tutti PM5", .chineseSimplified: "发送到所有PM5", .korean: "모든 PM5에 전송"],
        "Min Time Message": [.japanese: "※ 最短設定時間は20秒です", .english: "Min duration is 20s", .german: "Mindestdauer 20 Sek.", .french: "Durée min. 20s", .spanish: "Duración mín. 20s", .italian: "Durata min. 20s", .chineseSimplified: "最短设置时间为20秒", .korean: "최소 설정 시간은 20초입니다"],
        "Bulk Send Message": [.japanese: "台のPM5に一括送信", .english: "sync to PM5s", .german: "an PM5 sync.", .french: "sync. PM5", .spanish: "sync. PM5", .italian: "sync. PM5", .chineseSimplified: "批量同步到PM5", .korean: "PM5에 일괄 전송"],
        "Remaining": [.japanese: "残り", .english: "Remaining", .german: "Verbleibend", .french: "Restant", .spanish: "Restante", .italian: "Rimanente", .chineseSimplified: "剩余", .korean: "남은"],
        "Finish": [.japanese: "終了", .english: "FINISH", .german: "FERTIG", .french: "TERMINER", .spanish: "FINALIZAR", .italian: "FINE", .chineseSimplified: "完成", .korean: "완료"],
        "Practice Workout": [.japanese: "練習ワークアウト", .english: "PRACTICE WORKOUT", .german: "TRAINING", .french: "ENTRAÎNEMENT", .spanish: "ENTRENAMIENTO", .italian: "ALLENAMENTO", .chineseSimplified: "训练", .korean: "연습 운동"],
        "Max connection limit is 10 devices": [.japanese: "接続できるデバイスは最大10台までです", .english: "Max connection limit is 10 devices", .german: "Max. 10 Geräte verbindbar", .french: "Max. 10 appareils", .spanish: "Máx. 10 dispositivos", .italian: "Max. 10 dispositivi", .chineseSimplified: "最多可连接10台设备", .korean: "최대 10대 기기까지 연결 가능합니다"],
        
        // MARK: - Manager Session Custom Labels
        "Save 0-Record PM5s": [.japanese: "記録が0のPM5も残す", .english: "Save 0-Record PM5s", .german: "PM5 ohne Daten behalten", .french: "Conserver PM5 sans données", .spanish: "Conservar PM5 sin registros", .italian: "Mantieni PM5 senza dati", .chineseSimplified: "保留0记录PM5", .korean: "기록 0인 PM5도 유지"],
        "Manager Session Detail": [.japanese: "マネージャーモード詳細", .english: "Manager Session Detail", .german: "Manager-Session Details", .french: "Détails session Manager", .spanish: "Detalle sesión Manager", .italian: "Dettagli sessione Manager", .chineseSimplified: "管理员会话详情", .korean: "매니저 세션 상세"],
        "Connected Devices": [.japanese: "接続デバイス一覧", .english: "Connected Devices", .german: "Verbundene Geräte", .french: "Appareils connectés", .spanish: "Dispositivos conectados", .italian: "Dispositivi connessi", .chineseSimplified: "已连接设备", .korean: "연결된 기기 목록"],
        "Connected PM5s": [.japanese: "接続中のPM5", .english: "Connected PM5s", .german: "Verbundene PM5", .french: "PM5 connectés", .spanish: "PM5 conectados", .italian: "PM5 connessi", .chineseSimplified: "已连接的PM5", .korean: "연결된 PM5"],
        "Devices": [.japanese: "台のデバイス", .english: " Devices", .german: " Geräte", .french: " appareils", .spanish: " dispositivos", .italian: " dispositivi", .chineseSimplified: "台设备", .korean: "대의 기기"],
        
        // MARK: - Sort Order
        "Sort_Date_Desc": [.japanese: "日付（新しい順）", .english: "Date (Newest)", .german: "Datum (Neueste)", .french: "Date (Récent)", .spanish: "Fecha (Más reciente)", .italian: "Data (Più recente)", .chineseSimplified: "日期（最新）", .korean: "날짜 (최신순)"],
        "Sort_Date_Asc": [.japanese: "日付（古い順）", .english: "Date (Oldest)", .german: "Datum (Älteste)", .french: "Date (Ancien)", .spanish: "Fecha (Más antiguo)", .italian: "Data (Più vecchio)", .chineseSimplified: "日期（最旧）", .korean: "날짜 (오래된순)"],
        "Sort_Dist_Desc": [.japanese: "距離（長い順）", .english: "Dist (Longest)", .german: "Distanz (Längste)", .french: "Distance (Plus longue)", .spanish: "Distancia (Más larga)", .italian: "Distanza (Più lunga)", .chineseSimplified: "距离（最长）", .korean: "거리 (긴순)"],
        "Sort_Duration_Desc": [.japanese: "時間（長い順）", .english: "Time (Longest)", .german: "Zeit (Längste)", .french: "Temps (Plus long)", .spanish: "Tiempo (Más largo)", .italian: "Tempo (Più lungo)", .chineseSimplified: "时间（最长）", .korean: "시간 (긴순)"],
        
        // MARK: - Credits
        "Special Thanks": [.japanese: "協力者", .english: "Special Thanks", .german: "Danksagungen", .french: "Remerciements", .spanish: "Agradecimientos", .italian: "Ringraziamenti", .chineseSimplified: "特别感谢", .korean: "특별 감사"],
        "Development Environment": [.japanese: "開発環境", .english: "Dev Environment", .german: "Entwicklungsumgebung", .french: "Environnement dev", .spanish: "Entorno de desarrollo", .italian: "Ambiente di sviluppo", .chineseSimplified: "开发环境", .korean: "개발 환경"],
        "General Assistant": [.japanese: "メインアシスタント", .english: "Main Assistant", .german: "Hauptassistent", .french: "Assistant principal", .spanish: "Asistente principal", .italian: "Assistente principale", .chineseSimplified: "主要助手", .korean: "메인 어시스턴트"],
        "Code Assistant": [.japanese: "開発", .english: "Coding", .german: "Programmierung", .french: "Développement", .spanish: "Programación", .italian: "Programmazione", .chineseSimplified: "开发", .korean: "개발"],
        "Drawing Assistant": [.japanese: "画像生成", .english: "Design", .german: "Design", .french: "Design", .spanish: "Diseño", .italian: "Design", .chineseSimplified: "设计", .korean: "디자인"],
        "Mechanical": [.japanese: "機械", .english: "Mechanical", .german: "Maschinenbau", .french: "Mécanique", .spanish: "Mecánica", .italian: "Meccanica", .chineseSimplified: "机械", .korean: "기계"],
        "Information": [.japanese: "情報", .english: "Information", .german: "Informatik", .french: "Informatique", .spanish: "Informática", .italian: "Informatica", .chineseSimplified: "信息", .korean: "정보"],
        "Civil Engineering": [.japanese: "都市", .english: "Civil", .german: "Stadtbau", .french: "Génie civil", .spanish: "Ingeniería civil", .italian: "Ingegneria civile", .chineseSimplified: "土木工程", .korean: "토목"],
        "Architecture": [.japanese: "建築", .english: "Architecture", .german: "Architektur", .french: "Architecture", .spanish: "Arquitectura", .italian: "Architettura", .chineseSimplified: "建筑", .korean: "건축"],
        "Design": [.japanese: "デザイン", .english: "Design", .german: "Design", .french: "Design", .spanish: "Diseño", .italian: "Design", .chineseSimplified: "设计", .korean: "디자인"],
        "Advisor": [.japanese: "顧問・外部コーチ", .english: "Advisor", .german: "Berater", .french: "Conseiller", .spanish: "Asesor", .italian: "Consulente", .chineseSimplified: "顾问", .korean: "어드바이저"],
        
        // MARK: - Subscription Locks
        "Force Curve is Locked": [.japanese: "フォースカーブはロックされています", .english: "Force Curve is Locked", .german: "Force Curve gesperrt", .french: "Force Curve verrouillé", .spanish: "Force Curve bloqueado", .italian: "Force Curve bloccato", .chineseSimplified: "力量曲线已锁定", .korean: "포스 커브가 잠겨 있습니다"],
        "Upgrade to Pro to analyze your rowing form in real-time.": [.japanese: "Proプランにアップグレードして、リアルタイムでローイングフォームを分析しましょう。", .english: "Upgrade to Pro to analyze your rowing form in real-time.", .german: "Upgrade auf Pro für Echtzeit-Formanalyse.", .french: "Passez à Pro pour analyser en temps réel.", .spanish: "Actualice a Pro para analizar en tiempo real.", .italian: "Aggiorna a Pro per l'analisi in tempo reale.", .chineseSimplified: "升级到Pro以实时分析划桨姿势。", .korean: "Pro 플랜으로 업그레이드하여 실시간으로 조정 폼을 분석하세요."],
        "Unlock Force Curve": [.japanese: "フォースカーブを解放", .english: "Unlock Force Curve", .german: "Force Curve freischalten", .french: "Débloquer Force Curve", .spanish: "Desbloquear Force Curve", .italian: "Sblocca Force Curve", .chineseSimplified: "解锁力量曲线", .korean: "포스 커브 해제"],
        "Requires Manager Plan": [.japanese: "Proプラン以上が必要です", .english: "Requires Pro Plan or above", .german: "Pro-Plan oder höher erforderlich", .french: "Plan Pro ou supérieur requis", .spanish: "Requiere plan Pro o superior", .italian: "Richiesto piano Pro o superiore", .chineseSimplified: "需要Pro或更高计划", .korean: "Pro 이상 플랜이 필요합니다"],
        "Requires Pro Plan or above": [.japanese: "Proプラン以上が必要です", .english: "Requires Pro Plan or above", .german: "Pro-Plan oder höher erforderlich", .french: "Plan Pro ou supérieur requis", .spanish: "Requiere plan Pro o superior", .italian: "Richiesto piano Pro o superiore", .chineseSimplified: "需要Pro或更高计划", .korean: "Pro 이상 플랜이 필요합니다"],
        "Pro Plan Limit Notice": [.japanese: "Proプランでは最大4台まで接続できます。5台以上の接続にはManagerプランが必要です。", .english: "Pro Plan allows up to 4 devices. Upgrade to Manager Plan for more.", .german: "Pro-Plan erlaubt bis zu 4 Geräte. Upgrade auf Manager für mehr.", .french: "Le plan Pro permet jusqu'à 4 appareils. Passez au plan Manager pour plus.", .spanish: "El plan Pro permite hasta 4 dispositivos. Actualice al plan Manager para más.", .italian: "Il piano Pro consente fino a 4 dispositivi. Passa al piano Manager per aggiungerne altri.", .chineseSimplified: "Pro计划最多支持4台设备。如需连接更多，请升级至Manager计划。", .korean: "Pro 플랜은 최대 4대까지 연결할 수 있습니다. 5대 이상 연결하려면 Manager 플랜이 필요합니다."],
        "Race View is Locked": [.japanese: "レースビューはロックされています", .english: "Race View is Locked", .german: "Rennansicht gesperrt", .french: "Vue course verrouillée", .spanish: "Vista de carrera bloqueada", .italian: "Vista gara bloccata", .chineseSimplified: "竞赛视图已锁定", .korean: "레이스 뷰가 잠겨 있습니다"],
        "Upgrade to RowPilot MAX to visualize real-time racing, competitive leaderboards, and detailed gap tracking.": [.japanese: "RowPilot MAXにアップグレードして、リアルタイムレース、順位表、タイム差表示を解放しましょう。", .english: "Upgrade to RowPilot MAX to visualize real-time racing, competitive leaderboards, and detailed gap tracking.", .german: "Upgrade auf MAX für Live-Rennen und Bestenlisten.", .french: "Passez à MAX pour courses en direct et classements.", .spanish: "Actualice a MAX para carreras en vivo y tablas.", .italian: "Aggiorna a MAX per gare live e classifiche.", .chineseSimplified: "升级到RowPilot MAX以实时查看竞赛、排行榜。", .korean: "RowPilot MAX로 업그레이드하여 실시간 경주와 리더보드를 확인하세요."],
        "Unlock Race View (MAX)": [.japanese: "レースビューを解放 (MAX)", .english: "Unlock Race View (MAX)", .german: "Rennansicht freischalten (MAX)", .french: "Débloquer vue course (MAX)", .spanish: "Desbloquear vista carrera (MAX)", .italian: "Sblocca vista gara (MAX)", .chineseSimplified: "解锁竞赛视图 (MAX)", .korean: "레이스 뷰 해제 (MAX)"],
        "Ghost Race is Locked": [.japanese: "ゴーストレースはロックされています", .english: "Ghost Race is Locked", .german: "Geisterrennen gesperrt", .french: "Course fantôme verrouillée", .spanish: "Carrera fantasma bloqueada", .italian: "Gara fantasma bloccata", .chineseSimplified: "幽灵赛跑已锁定", .korean: "고스트 레이스가 잠겨 있습니다"],
        "Upgrade to Pro or above to race against your past indoor records in real-time.": [.japanese: "Proプラン以上にアップグレードして、過去の屋内練習記録とリアルタイムで競い合いましょう。", .english: "Upgrade to Pro or above to race against your past indoor records in real-time.", .german: "Upgrade auf Pro+ um gegen eigene Aufzeichnungen zu rennen.", .french: "Passez à Pro+ pour courir contre vos anciens records.", .spanish: "Actualice a Pro+ para competir contra sus propios registros.", .italian: "Aggiorna a Pro+ per gareggiare contro i tuoi vecchi record.", .chineseSimplified: "升级到Pro或更高版本与过去的室内记录实时竞争。", .korean: "Pro 이상 플랜으로 업그레이드하여 과거 실내 기록과 실시간으로 경쟁하세요."],
        "Unlock Ghost Race": [.japanese: "ゴーストレースを解放", .english: "Unlock Ghost Race", .german: "Geisterrennen freischalten", .french: "Débloquer course fantôme", .spanish: "Desbloquear carrera fantasma", .italian: "Sblocca gara fantasma", .chineseSimplified: "解锁幽灵赛跑", .korean: "고스트 레이스 해제"],
        "Select Past Record for Race": [.japanese: "過去の練習記録を選択", .english: "Select Past Record for Race", .german: "Vergangene Aufzeichnung wählen", .french: "Sélectionner ancienne séance", .spanish: "Seleccionar registro anterior", .italian: "Seleziona record passato", .chineseSimplified: "选择过去的记录进行竞赛", .korean: "과거 기록 선택하여 경주"],
        "No past indoor records found.": [.japanese: "過去の屋内練習記録が見つかりません。", .english: "No past indoor records found.", .german: "Keine vergangenen Indoor-Aufzeichnungen.", .french: "Aucun enregistrement indoor passé.", .spanish: "No se encontraron registros indoor anteriores.", .italian: "Nessun record indoor passato trovato.", .chineseSimplified: "找不到过去的室内记录。", .korean: "과거 실내 기록을 찾을 수 없습니다."],
        "Manager Session (%d devices)": [.japanese: "マネージャーセッション (%d台のデバイス)", .english: "Manager Session (%d devices)", .german: "Manager-Session (%d Geräte)", .french: "Session manager (%d appareils)", .spanish: "Sesión manager (%d dispositivos)", .italian: "Sessione manager (%d dispositivi)", .chineseSimplified: "管理员会话 (%d台设备)", .korean: "매니저 세션 (%d개 기기)"],
        "Race with Past Self": [.japanese: "過去の自分とレース", .english: "Race with Past Self"],
        "Opponent: %@ (%.0fm)": [.japanese: "対戦相手: %@ (%.0fm)", .english: "Opponent: %@ (%.0fm)"],
        
        // MARK: - Sharing & Import
        "About Export Formats": [.japanese: "出力形式について", .english: "About Export Formats", .german: "Exportformate", .french: "Formats d'export", .spanish: "Formatos de exportación", .italian: "Formati di esportazione", .chineseSimplified: "导出格式说明", .korean: "내보내기 형식 안내"],
        "rowpilot_desc": [.japanese: "【.rowpilot形式】\nRowPilotアプリ間で完全なデータを共有するための専用形式です。グラフ用の時系列データ（ストロークごとの情報）や位置情報、クルー情報などが全て含まれます。他の端末のRowPilotアプリへデータ移行・インポートしたい場合に選択してください。", .english: "[.rowpilot format]\nA proprietary format for sharing complete data between RowPilot apps. It includes all time-series data for graphs (stroke-by-stroke info), location data, and crew details. Choose this if you want to import/transfer data to RowPilot on another device.", .german: "[.rowpilot Format]\nEigenformat für vollständige Datenfreigabe zwischen RowPilot-Apps.", .french: "[Format .rowpilot]\nFormat propriétaire pour partager toutes les données entre apps RowPilot.", .spanish: "[Formato .rowpilot]\nFormato propietario para compartir datos completos entre apps RowPilot.", .italian: "[Formato .rowpilot]\nFormato proprietario per condividere dati completi tra le app RowPilot.", .chineseSimplified: "【.rowpilot格式】\nRowPilot应用间共享完整数据的专用格式。", .korean: "[.rowpilot 형식]\nRowPilot 앱 간 완전한 데이터를 공유하기 위한 전용 형식입니다."],
        "csv_desc": [.japanese: "【.csv形式 (RowPilot MAX限定)】\nExcelやGoogleスプレッドシートなどの表計算ソフトで管理・分析するための一般的な形式です。日付、時間、距離、平均ペース、平均SPM、平均ワット、デバイス情報、メモなどのサマリーに加え、単体記録では時系列データも出力されます。", .english: "[.csv format (RowPilot MAX only)]\nA standard format for managing and analyzing data in spreadsheets like Excel or Google Sheets. Includes workout summary (date, duration, distance, average pace, SPM, average watt, device info, notes) as well as time-series data for individual records.", .german: "[.csv Format (nur MAX)]\nStandardformat für Tabellenkalkulationen mit Zusammenfassung und Zeitreihendaten.", .french: "[Format .csv (MAX uniquement)]\nFormat standard pour tableurs incluant résumé et données chronologiques.", .spanish: "[Formato .csv (solo MAX)]\nFormato estándar para hojas de cálculo con resumen y datos de series temporales.", .italian: "[Formato .csv (solo MAX)]\nFormato standard per fogli di calcolo con riepilogo e serie temporali.", .chineseSimplified: "【.csv格式 (仅限RowPilot MAX)】\n用于Excel等电子表格的通用格式，包含摘要及时间序列数据。", .korean: "[.csv 형식 (RowPilot MAX 전용)]\nExcel 등 스프레드시트용 범용 형식. 요약 및 시계열 데이터가 저장됩니다."],
        "Share RowPilot Data (.rowpilot)": [.japanese: "RowPilotデータとして共有 (.rowpilot)", .english: "Share RowPilot Data (.rowpilot)", .german: "RowPilot-Daten teilen (.rowpilot)", .french: "Partager données RowPilot (.rowpilot)", .spanish: "Compartir datos RowPilot (.rowpilot)", .italian: "Condividi dati RowPilot (.rowpilot)", .chineseSimplified: "共享RowPilot数据 (.rowpilot)", .korean: "RowPilot 데이터 공유 (.rowpilot)"],
        "Export CSV (.csv)": [.japanese: "CSV形式でエクスポート (.csv)", .english: "Export CSV (.csv)", .german: "CSV exportieren (.csv)", .french: "Exporter CSV (.csv)", .spanish: "Exportar CSV (.csv)", .italian: "Esporta CSV (.csv)", .chineseSimplified: "导出CSV (.csv)", .korean: "CSV 내보내기 (.csv)"],
        "Export CSV (.csv) 👑": [.japanese: "CSV形式でエクスポート (.csv) 👑", .english: "Export CSV (.csv) 👑", .german: "CSV exportieren (.csv) 👑", .french: "Exporter CSV (.csv) 👑", .spanish: "Exportar CSV (.csv) 👑", .italian: "Esporta CSV (.csv) 👑", .chineseSimplified: "导出CSV (.csv) 👑", .korean: "CSV 내보내기 (.csv) 👑"],
        "RowPilot MAX Exclusive": [.japanese: "RowPilot MAX限定機能", .english: "RowPilot MAX Exclusive", .german: "Nur für RowPilot MAX", .french: "Exclusif RowPilot MAX", .spanish: "Exclusivo RowPilot MAX", .italian: "Esclusivo RowPilot MAX", .chineseSimplified: "RowPilot MAX专属功能", .korean: "RowPilot MAX 전용 기능"],
        "CSV export is a RowPilot MAX exclusive feature. Upgrade to unlock this feature.": [.japanese: "CSV出力はRowPilot MAX限定機能です。アップグレードして機能を開放しましょう。", .english: "CSV export is a RowPilot MAX exclusive feature. Upgrade to unlock this feature.", .german: "CSV-Export ist MAX exklusiv. Upgrade erforderlich.", .french: "Export CSV exclusif MAX. Upgrade pour débloquer.", .spanish: "Exportación CSV exclusiva MAX. Actualice para desbloquear.", .italian: "Export CSV esclusivo MAX. Aggiorna per sbloccare.", .chineseSimplified: "CSV导出是RowPilot MAX专属功能。升级以解锁此功能。", .korean: "CSV 내보내기는 RowPilot MAX 전용 기능입니다. 업그레이드하여 기능을 해제하세요."],
        "View Plans": [.japanese: "プランを見る", .english: "View Plans", .german: "Pläne ansehen", .french: "Voir les plans", .spanish: "Ver planes", .italian: "Vedi piani", .chineseSimplified: "查看计划", .korean: "플랜 보기"],
        "Share Confirmation": [.japanese: "共有の確認", .english: "Share Confirmation", .german: "Freigabe bestätigen", .french: "Confirmer le partage", .spanish: "Confirmar compartición", .italian: "Conferma condivisione", .chineseSimplified: "共享确认", .korean: "공유 확인"],
        "Share to \"%@\"?": [.japanese: "\"%@\" に共有しますか？", .english: "Share to \"%@\"?", .german: "An \"%@\" senden?", .french: "Partager à \"%@\"?", .spanish: "¿Compartir con \"%@\"?", .italian: "Condividi con \"%@\"?", .chineseSimplified: "共享给\"%@\"?", .korean: "\"%@\"에 공유하시겠습니까?"],
        "Sharing": [.japanese: "ワークアウト共有", .english: "Workout Sharing", .german: "Trainingsfreigabe", .french: "Partage d'entraîn.", .spanish: "Compartir entrenamiento", .italian: "Condivisione allenamento", .chineseSimplified: "训练共享", .korean: "운동 공유"],
        "Sharing Name": [.japanese: "共有時の名前", .english: "Sharing Name", .german: "Freigabename", .french: "Nom de partage", .spanish: "Nombre de compartición", .italian: "Nome condivisione", .chineseSimplified: "共享名称", .korean: "공유 이름"],
        "Sharing Name Hint": [.japanese: "※ 強制ではありませんが、Team、MAXプランでチーム共有を受ける際に必要となります。", .english: "* Not required, but needed when receiving team sharing under Team/MAX plans.", .german: "* Optional, aber erforderlich für Team/MAX Teamfreigabe.", .french: "* Optionnel, nécessaire pour partage d'équipe Team/MAX.", .spanish: "* Opcional, pero necesario para compartición Team/MAX.", .italian: "* Opzionale, necessario per la condivisione Team/MAX.", .chineseSimplified: "* 非必填，但在Team/MAX计划下接收团队共享时需要。", .korean: "* 필수는 아니지만 Team/MAX 플랜에서 팀 공유 시 필요합니다."],
        "Share": [.japanese: "共有", .english: "Share", .german: "Teilen", .french: "Partager", .spanish: "Compartir", .italian: "Condividi", .chineseSimplified: "共享", .korean: "공유"],
        "Share Workout": [.japanese: "ワークアウトを共有", .english: "Share Workout", .german: "Training teilen", .french: "Partager l'entraîn.", .spanish: "Compartir entrenamiento", .italian: "Condividi allenamento", .chineseSimplified: "共享训练", .korean: "운동 공유"],
        "Auto Share After Save": [.japanese: "保存後に共有を提案", .english: "Suggest Sharing After Save", .german: "Nach Speichern teilen", .french: "Partager après sauvegarde", .spanish: "Sugerir compartir al guardar", .italian: "Condividi dopo salvataggio", .chineseSimplified: "保存后建议共享", .korean: "저장 후 공유 제안"],
        "Auto Share Desc": [.japanese: "マネージャーモードで保存した後、各デバイスへの共有を提案します", .english: "Suggest sharing to each device after saving in Manager Mode", .german: "Nach Manager-Speicherung Freigabe vorschlagen.", .french: "Suggérer partage après sauvegarde en mode Manager.", .spanish: "Sugerir compartir a cada dispositivo al guardar en Manager.", .italian: "Suggerisci condivisione dopo salvataggio in Manager Mode.", .chineseSimplified: "在Manager模式保存后建议向各设备共享", .korean: "매니저 모드에서 저장 후 각 기기로 공유를 제안합니다"],
        "Import Behavior": [.japanese: "受信時の動作", .english: "Import Behavior", .german: "Empfangsverhalten", .french: "Comportement réception", .spanish: "Comportamiento de recepción", .italian: "Comportamento ricezione", .chineseSimplified: "接收时的行为", .korean: "수신 시 동작"],
        "Import Behavior Desc": [.japanese: "他のデバイスから共有されたワークアウトの受信方法を選択します", .english: "Choose how to handle workouts shared from other devices", .german: "Wie sollen geteilte Trainings empfangen werden?", .french: "Choisissez comment gérer les entraînements reçus.", .spanish: "Elige cómo manejar entrenamientos compartidos.", .italian: "Scegli come gestire gli allenamenti condivisi.", .chineseSimplified: "选择如何处理其他设备共享的训练", .korean: "다른 기기에서 공유한 운동 처리 방법을 선택하세요"],
        "自動インポート": [.japanese: "自動インポート", .english: "Auto Import", .german: "Auto-Import", .french: "Import auto", .spanish: "Importar auto", .italian: "Import automatico", .chineseSimplified: "自动导入", .korean: "자동 가져오기"],
        "毎回確認": [.japanese: "毎回確認", .english: "Ask Each Time", .german: "Jedes Mal fragen", .french: "Demander à chaque fois", .spanish: "Preguntar cada vez", .italian: "Chiedi ogni volta", .chineseSimplified: "每次询问", .korean: "매번 확인"],
        "受信しない": [.japanese: "受信しない", .english: "Reject", .german: "Ablehnen", .french: "Refuser", .spanish: "Rechazar", .italian: "Rifiuta", .chineseSimplified: "不接收", .korean: "거부"],
        "Skip": [.japanese: "スキップ", .english: "Skip", .german: "Überspringen", .french: "Ignorer", .spanish: "Omitir", .italian: "Salta", .chineseSimplified: "跳过", .korean: "건너뛰기"],
        
        // MARK: - Invite Code & Share Request
        "Team & MAX Management": [.japanese: "Team & MAX 管理", .english: "Team & MAX Management", .german: "Team & MAX Verwaltung", .french: "Gestion Team & MAX", .spanish: "Gestión Team & MAX", .italian: "Gestione Team & MAX", .chineseSimplified: "Team & MAX 管理", .korean: "Team & MAX 관리"],
        "Teammates can share RowPilot Manager features.": [.japanese: "チームメンバーにManagerプランを共有できます。", .english: "Teammates can share RowPilot Manager features.", .german: "Mitglieder können Manager-Funktionen teilen.", .french: "Les membres peuvent partager les fonctions Manager.", .spanish: "Los miembros pueden compartir funciones Manager.", .italian: "I membri possono condividere le funzioni Manager.", .chineseSimplified: "队友可以共享RowPilot Manager功能。", .korean: "팀원이 RowPilot Manager 기능을 공유할 수 있습니다."],
        "SHARING SLOTS": [.japanese: "共有枠", .english: "SHARING SLOTS", .german: "FREIGABE-SLOTS", .french: "SLOTS DE PARTAGE", .spanish: "CUPOS DE COMPARTICIÓN", .italian: "SLOT DI CONDIVISIONE", .chineseSimplified: "共享名额", .korean: "공유 슬롯"],
        "Shared Members": [.japanese: "共有中のメンバー", .english: "Shared Members", .german: "Freigegebene Mitglieder", .french: "Membres partagés", .spanish: "Miembros compartidos", .italian: "Membri condivisi", .chineseSimplified: "已共享成员", .korean: "공유 중인 멤버"],
        "Manager Sharing": [.japanese: "Manager Plan 共有管理", .english: "Manager Sharing", .german: "Manager-Freigabe", .french: "Partage Manager", .spanish: "Compartición Manager", .italian: "Condivisione Manager", .chineseSimplified: "Manager Plan 共享管理", .korean: "매니저 공유"],
        "Manager Plan Sharing Help": [.japanese: "共有についてのヘルプ", .english: "Manager Plan Sharing Help", .german: "Hilfe Manager-Freigabe", .french: "Aide partage Manager", .spanish: "Ayuda compartición Manager", .italian: "Aiuto condivisione Manager", .chineseSimplified: "共享帮助", .korean: "매니저 공유 도움말"],
        "Workout Imported": [.japanese: "ワークアウトをインポートしました", .english: "Workout Imported", .german: "Training importiert", .french: "Entraîn. importé", .spanish: "Entrenamiento importado", .italian: "Allenamento importato", .chineseSimplified: "训练已导入", .korean: "운동이 가져와졌습니다"],
        "Duplicate Record": [.japanese: "この記録は既にインポート済みです", .english: "This record has already been imported", .german: "Dieser Datensatz wurde bereits importiert", .french: "Cet enregistrement a déjà été importé", .spanish: "Este registro ya ha sido importado", .italian: "Questo record è già stato importato", .chineseSimplified: "该记录已导入", .korean: "이 기록은 이미 가져왔습니다"],
        "Import Failed": [.japanese: "インポートに失敗しました", .english: "Import Failed", .german: "Import fehlgeschlagen", .french: "Importation échouée", .spanish: "Importación fallida", .italian: "Importazione fallita", .chineseSimplified: "导入失败", .korean: "가져오기 실패"],
        "Save Results": [.japanese: "結果を保存", .english: "Save Results", .german: "Ergebnisse speichern", .french: "Enregistrer résultats", .spanish: "Guardar resultados", .italian: "Salva risultati", .chineseSimplified: "保存结果", .korean: "결과 저장"],
        "Finish Workout": [.japanese: "ワークアウトを終了", .english: "Finish Workout", .german: "Training beenden", .french: "Terminer l'entraîn.", .spanish: "Finalizar entrenamiento", .italian: "Termina allenamento", .chineseSimplified: "完成训练", .korean: "운동 종료"],
        "Finish without saving": [.japanese: "保存せずに終了", .english: "Finish without saving", .german: "Ohne Speichern beenden", .french: "Terminer sans enregistrer", .spanish: "Finalizar sin guardar", .italian: "Termina senza salvare", .chineseSimplified: "不保存即完成", .korean: "저장하지 않고 종료"],
        "Save and Finish": [.japanese: "保存して終了", .english: "Save and Finish", .german: "Speichern und beenden", .french: "Enregistrer et terminer", .spanish: "Guardar y finalizar", .italian: "Salva e termina", .chineseSimplified: "保存并完成", .korean: "저장하고 종료"],
        "Are you sure you want to finish without saving?": [.japanese: "保存せずに終了してよろしいですか？", .english: "Are you sure you want to finish without saving?", .german: "Ohne Speichern beenden?", .french: "Terminer sans enregistrer?", .spanish: "¿Finalizar sin guardar?", .italian: "Terminare senza salvare?", .chineseSimplified: "确定要不保存就退出吗？", .korean: "저장하지 않고 종료하시겠습니까?"],
        "Would you like to save current results before repeating?": [.japanese: "繰り返す前に現在の結果を保存しますか？", .english: "Would you like to save current results before repeating?", .german: "Vor Wiederholung speichern?", .french: "Enregistrer avant de répéter?", .spanish: "¿Guardar antes de repetir?", .italian: "Salvare prima di ripetere?", .chineseSimplified: "重复前要保存当前结果吗？", .korean: "반복하기 전에 현재 결과를 저장하시겠습니까?"],
        "Back": [.japanese: "戻る", .english: "Back", .german: "Zurück", .french: "Retour", .spanish: "Atrás", .italian: "Indietro", .chineseSimplified: "返回", .korean: "뒤로"],
        "Manager Session": [.japanese: "マネージャーセッション", .english: "Manager Session", .german: "Manager-Session", .french: "Session Manager", .spanish: "Sesión Manager", .italian: "Sessione Manager", .chineseSimplified: "管理员会话", .korean: "매니저 세션"],
        "History": [.japanese: "履歴", .english: "History", .german: "Verlauf", .french: "Historique", .spanish: "Historial", .italian: "Cronologia", .chineseSimplified: "历史记录", .korean: "기록"],
        "Workout Details": [.japanese: "ワークアウト詳細", .english: "Workout Details", .german: "Trainingsdetails", .french: "Détails de l'entraîn.", .spanish: "Detalles del entrenamiento", .italian: "Dettagli allenamento", .chineseSimplified: "训练详情", .korean: "운동 상세"],
        
        // MARK: - Deletion Alerts
        "Delete All Workouts": [.japanese: "すべてのワークアウトを消去", .english: "Delete All Workouts", .german: "Alle Trainings löschen", .french: "Supprimer tous les entraîn.", .spanish: "Eliminar todos los entrenamientos", .italian: "Elimina tutti gli allenamenti", .chineseSimplified: "删除所有训练", .korean: "모든 운동 삭제"],
        "Delete All Alert Message": [.japanese: "すべてのワークアウトデータを消去しますか？この操作は取り消せません。", .english: "Are you sure you want to delete all workout data? This action cannot be undone.", .german: "Alle Trainingsdaten löschen? Nicht rückgängig machbar.", .french: "Supprimer toutes les données? Irréversible.", .spanish: "¿Eliminar todos los datos? No se puede deshacer.", .italian: "Eliminare tutti i dati? Irreversibile.", .chineseSimplified: "确定要删除所有训练数据吗？此操作不可撤销。", .korean: "모든 운동 데이터를 삭제하시겠습니까? 이 작업은 취소할 수 없습니다."],
        "Delete Record": [.japanese: "記録の削除", .english: "Delete Record", .german: "Aufzeichnung löschen", .french: "Supprimer l'enregistrement", .spanish: "Eliminar registro", .italian: "Elimina record", .chineseSimplified: "删除记录", .korean: "기록 삭제"],
        "Delete Record Message": [.japanese: "この記録を削除しますか？\n削除されたデータは復元できません。", .english: "Are you sure you want to delete this record? This action cannot be undone.", .german: "Aufzeichnung löschen? Nicht rückgängig machbar.", .french: "Supprimer cet enregistrement? Irréversible.", .spanish: "¿Eliminar este registro? No se puede deshacer.", .italian: "Eliminare questo record? Irreversibile.", .chineseSimplified: "确定要删除此记录吗？删除后无法恢复。", .korean: "이 기록을 삭제하시겠습니까?\n삭제된 데이터는 복원할 수 없습니다."],
        "Delete Session Message": [.japanese: "このセッション内のすべての記録（%d件）を削除しますか？\n削除されたデータは復元できません。", .english: "Are you sure you want to delete all %d records in this session? This action cannot be undone.", .german: "Alle %d Aufzeichnungen löschen? Nicht rückgängig machbar.", .french: "Supprimer les %d enregistrements? Irréversible.", .spanish: "¿Eliminar los %d registros? No se puede deshacer.", .italian: "Eliminare tutti i %d record? Irreversibile.", .chineseSimplified: "确定要删除此会话的所有%d条记录吗？删除后无法恢复。", .korean: "이 세션의 모든 %d개 기록을 삭제하시겠습니까?\n삭제된 데이터는 복원할 수 없습니다."],
        
        // MARK: - Rigging & Oars
        "Port": [.japanese: "バウサイド (Port)", .english: "Port (Bow)", .german: "Backbord (Port)", .french: "Bâbord (Port)", .spanish: "Babor (Port)", .italian: "Babordo (Port)", .chineseSimplified: "左舷 (Port)", .korean: "포트 (바우사이드)"],
        "Starboard": [.japanese: "ストサイド (Stbd)", .english: "Starboard (Str)", .german: "Steuerbord (Stbd)", .french: "Tribord (Str)", .spanish: "Estribor (Str)", .italian: "Tribordo (Str)", .chineseSimplified: "右舷 (Stbd)", .korean: "스타보드 (스트사이드)"],
        "Rigging & Oars": [.japanese: "艇・オール調整", .english: "Rigging & Oars", .german: "Rigging & Ruder", .french: "Gréement & Rames", .spanish: "Aparejo & Remos", .italian: "Attrezzatura & Remi", .chineseSimplified: "装备与桨", .korean: "리깅 & 오어"],
        "Single Scull Default": [.japanese: "シングルスカル初期設定", .english: "Single Scull Default", .german: "Einer-Standard", .french: "Skiff par défaut", .spanish: "Yola estándar", .italian: "Singolo predefinito", .chineseSimplified: "单人艇默认", .korean: "싱글 스컬 기본값"],
        "Oar Rigging": [.japanese: "オールの調整", .english: "Oar Rigging", .german: "Ruder-Rigging", .french: "Gréement rame", .spanish: "Aparejo remo", .italian: "Rigging remo", .chineseSimplified: "桨的装备", .korean: "오어 리깅"],
        "Boat Rigging": [.japanese: "艇のリギング", .english: "Boat Rigging", .german: "Boot-Rigging", .french: "Gréement bateau", .spanish: "Aparejo bote", .italian: "Rigging barca", .chineseSimplified: "艇的装备", .korean: "보트 리깅"],
        "Total Length": [.japanese: "全長", .english: "Total Length", .german: "Gesamtlänge", .french: "Longueur totale", .spanish: "Longitud total", .italian: "Lunghezza totale", .chineseSimplified: "全长", .korean: "전체 길이"],
        "Inboard": [.japanese: "インボード", .english: "Inboard", .german: "Innenschaft", .french: "Interne", .spanish: "Inboard", .italian: "Inboard", .chineseSimplified: "内轴", .korean: "인보드"],
        "Outboard": [.japanese: "アウトボード", .english: "Outboard", .german: "Außenschaft", .french: "Externe", .spanish: "Outboard", .italian: "Outboard", .chineseSimplified: "外轴", .korean: "아웃보드"],
        "Blade Type": [.japanese: "ブレード形状", .english: "Blade Type", .german: "Blatttyp", .french: "Type de pale", .spanish: "Tipo de pala", .italian: "Tipo di pala", .chineseSimplified: "桨叶类型", .korean: "블레이드 유형"],
        "Span / Spread": [.japanese: "スパン / スプレッド", .english: "Span / Spread", .german: "Span / Spreizung", .french: "Écart / Largeur", .spanish: "Vano / Distancia", .italian: "Apertura / Larghezza", .chineseSimplified: "间距 / 展度", .korean: "스팬 / 스프레드"],
        "Work Height": [.japanese: "ハイト (シート面〜)", .english: "Work Height", .german: "Arbeitshöhe", .french: "Hauteur de travail", .spanish: "Altura de trabajo", .italian: "Altezza di lavoro", .chineseSimplified: "工作高度", .korean: "작업 높이"],
        "Pitch": [.japanese: "ピッチ (度)", .english: "Pitch", .german: "Neigung (°)", .french: "Inclinaison (°)", .spanish: "Ángulo (°)", .italian: "Inclinazione (°)", .chineseSimplified: "俯仰角 (度)", .korean: "피치 (도)"],
        "Footstretch": [.japanese: "フットストレッチ", .english: "Footstretch", .german: "Fußstreckung", .french: "Extension des pieds", .spanish: "Extensión de pies", .italian: "Estensione piedi", .chineseSimplified: "脚部伸展", .korean: "풋스트레치"],
        "Scull": [.japanese: "スカル", .english: "Scull", .german: "Skull", .french: "Aviron de pointe", .spanish: "Espadín", .italian: "Vogare a due remi", .chineseSimplified: "双桨", .korean: "스컬"],
        "Sweep": [.japanese: "スイープ", .english: "Sweep", .german: "Riemen", .french: "Aviron de couple", .spanish: "Remo de par", .italian: "Vogare a puntone", .chineseSimplified: "单桨", .korean: "스윕"],
        "Setup Name": [.japanese: "設定名", .english: "Setup Name", .german: "Einstellungsname", .french: "Nom de config.", .spanish: "Nombre de config.", .italian: "Nome configurazione", .chineseSimplified: "设置名称", .korean: "설정 이름"],
        "Boat Type": [.japanese: "艇種", .english: "Boat Type", .german: "Bootstyp", .french: "Type de bateau", .spanish: "Tipo de bote", .italian: "Tipo di barca", .chineseSimplified: "艇种", .korean: "보트 유형"],
        "Oar Type": [.japanese: "オール形式", .english: "Oar Type", .german: "Rudertyp", .french: "Type de rame", .spanish: "Tipo de remo", .italian: "Tipo di remo", .chineseSimplified: "桨型", .korean: "오어 유형"],
        "Save Setup": [.japanese: "設定を保存", .english: "Save Setup", .german: "Einstellung speichern", .french: "Enregistrer config.", .spanish: "Guardar config.", .italian: "Salva configurazione", .chineseSimplified: "保存设置", .korean: "설정 저장"],
        "Create New Setup": [.japanese: "新規リギング設定作成", .english: "Create New Setup", .german: "Neue Einstellung", .french: "Nouvelle config.", .spanish: "Nueva config.", .italian: "Nuova configurazione", .chineseSimplified: "创建新设置", .korean: "새 설정 만들기"],
        "Edit Setup": [.japanese: "リギング設定編集", .english: "Edit Setup", .german: "Einstellung bearbeiten", .french: "Modifier config.", .spanish: "Editar config.", .italian: "Modifica configurazione", .chineseSimplified: "编辑设置", .korean: "설정 편집"],
        "Active Setup": [.japanese: "使用中の設定", .english: "Active Setup", .german: "Aktive Einstellung", .french: "Config. active", .spanish: "Config. activa", .italian: "Configurazione attiva", .chineseSimplified: "使用中的设置", .korean: "사용 중인 설정"],
        "Top View": [.japanese: "上部からの視点 (真上)", .english: "Top View (Overhead)", .german: "Draufsicht", .french: "Vue de dessus", .spanish: "Vista superior", .italian: "Vista dall'alto", .chineseSimplified: "俯视图", .korean: "상단 뷰"],
        "Diagonal View": [.japanese: "斜めからの視点 (立体プレビュー)", .english: "Diagonal View (3D Preview)", .german: "Diagonalansicht (3D)", .french: "Vue diagonale (3D)", .spanish: "Vista diagonal (3D)", .italian: "Vista diagonale (3D)", .chineseSimplified: "斜视图 (3D)", .korean: "대각선 뷰 (3D)"],
        "Side View": [.japanese: "横からの視点 (ハイト/ピッチ)", .english: "Side View (Height & Pitch)", .german: "Seitenansicht", .french: "Vue latérale", .spanish: "Vista lateral", .italian: "Vista laterale", .chineseSimplified: "侧视图", .korean: "측면 뷰"],
        "Use Active": [.japanese: "適用する", .english: "Use Active", .german: "Anwenden", .french: "Appliquer", .spanish: "Aplicar", .italian: "Applica", .chineseSimplified: "应用", .korean: "적용"],
        "Total Length Highlight Description": [.japanese: "全長: ブレードの先端からハンドルの端までの全体の長さです。", .english: "Total Length: Overall length from the blade tip to the handle end.", .german: "Gesamtlänge: Von Blattspitze bis Griffende.", .french: "Longueur totale: De la pointe de pale au bout de la poignée.", .spanish: "Longitud total: De la punta de pala al extremo del mango.", .italian: "Lunghezza totale: Dalla punta della pala all'estremità del manico.", .chineseSimplified: "全长: 从桨叶尖端到把手末端的整体长度。", .korean: "전체 길이: 블레이드 끝에서 핸들 끝까지의 전체 길이입니다."],
        "Inboard Highlight Description": [.japanese: "インボード: カラー(ボタン)からハンドルの端までの内側の長さです。", .english: "Inboard: Inward length from the collar (button) to the handle end.", .german: "Innenschaft: Länge vom Collar bis Griffende.", .french: "Interne: Longueur du collier à la poignée.", .spanish: "Inboard: Longitud desde el collarín hasta el mango.", .italian: "Inboard: Lunghezza dal collarino all'estremità del manico.", .chineseSimplified: "内轴: 从卡圈到把手末端的内侧长度。", .korean: "인보드: 칼라(버튼)에서 핸들 끝까지의 내측 길이입니다."],
        "Outboard Highlight Description": [.japanese: "アウトボード: カラー(ボタン)からブレードの先端までの外側の長さです。", .english: "Outboard: Outward length from the collar (button) to the blade tip.", .german: "Außenschaft: Länge vom Collar bis Blattspitze.", .french: "Externe: Longueur du collier à la pointe de pale.", .spanish: "Outboard: Longitud del collarín a la punta de pala.", .italian: "Outboard: Lunghezza dal collarino alla punta della pala.", .chineseSimplified: "外轴: 从卡圈到桨叶尖端的外侧长度。", .korean: "아웃보드: 칼라(버튼)에서 블레이드 끝까지의 외측 길이입니다."],
        "Span Highlight Description": [.japanese: "スパン/スプレッド: 左右のピン間隔(スカル)または艇の中心線からピンまでの距離(スイープ)です。", .english: "Span/Spread: Distance between pins (scull) or centerline to pin (sweep).", .german: "Span: Pinabstand (Skull) oder Mittellinie zu Pin (Riemen).", .french: "Écart: Distance entre pivots (couple) ou axe-pivot (pointe).", .spanish: "Vano: Distancia entre pivotes (par) o eje-pivote (individ.).", .italian: "Apertura: Distanza tra perni (scull) o asse-perno (puntone).", .chineseSimplified: "间距: 左右销钉距离(双桨)或中线到销钉距离(单桨)。", .korean: "스팬: 핀 간격(스컬) 또는 중심선에서 핀까지의 거리(스윕)."],
        "Height Highlight Description": [.japanese: "ハイト (シート面から): シートの最も低い位置からゲート(クラッチ)底面までの垂直高さです。", .english: "Work Height: Vertical height from the lowest point of seat to bottom of oarlock.", .german: "Arbeitshöhe: Vertikale Höhe vom tiefsten Sitzteil bis Dolle.", .french: "Hauteur: Hauteur verticale du point le plus bas du siège à la dame de nage.", .spanish: "Altura: Altura vertical del punto más bajo del asiento a la toletara.", .italian: "Altezza: Altezza verticale dal punto più basso del sedile alla forcola.", .chineseSimplified: "工作高度: 从座位最低点到桨架底部的垂直高度。", .korean: "작업 높이: 시트 최저점에서 오어락 바닥까지의 수직 높이입니다."],
        "Pitch Highlight Description": [.japanese: "ピッチ: ゲート(クラッチ)の垂直に対する傾き角度（通常は艇尾・外側へ4°〜6°）です。", .english: "Pitch: Angle of oarlock pin relative to vertical (normally 4° to 6°).", .german: "Neigung: Winkel des Dollen-Pins zur Vertikale (normal 4° bis 6°).", .french: "Inclinaison: Angle de la dame de nage par rapport à la verticale (4° à 6°).", .spanish: "Ángulo: Ángulo del pivote de la toletara respecto a la vertical (4° a 6°).", .italian: "Inclinazione: Angolo del perno della forcola rispetto alla verticale (4° a 6°).", .chineseSimplified: "俯仰角: 桨架销钉相对于垂直方向的角度（通常为4°到6°）。", .korean: "피치: 수직에 대한 오어락 핀의 각도(보통 4° ~ 6°)."],
        "Footstretch Highlight Description": [.japanese: "フットストレッチ: ピン中心線からフットプレート(ヒール部)までの前後位置です。", .english: "Footstretch: Distance from pin centerline to the heels of footplate.", .german: "Fußstreckung: Abstand von Pin-Mittellinie zum Fußbrett (Fersen).", .french: "Extension: Distance de l'axe du pivot au talon du repose-pieds.", .spanish: "Extensión: Distancia del eje del pivote al talón del reposapiés.", .italian: "Estensione: Distanza dall'asse del perno al tallone della pedaliera.", .chineseSimplified: "脚部伸展: 从销钉中心线到脚踏板（脚跟）的前后距离。", .korean: "풋스트레치: 핀 중심선에서 풋플레이트(발뒤꿈치)까지의 전후 위치."],
        "Active Setup Indicator": [.japanese: "使用中", .english: "Active", .german: "Aktiv", .french: "Actif", .spanish: "Activo", .italian: "Attivo", .chineseSimplified: "使用中", .korean: "사용 중"],
        "No Rigging Setups": [.japanese: "保存されたリギング設定はありません", .english: "No saved rigging setups.", .german: "Keine Rigging-Einstellungen.", .french: "Aucune config. de gréement.", .spanish: "No hay configs. de aparejo.", .italian: "Nessuna config. rigging.", .chineseSimplified: "没有保存的装备设置。", .korean: "저장된 리깅 설정이 없습니다."],
        "Rigging Setups List": [.japanese: "リギング設定一覧", .english: "Rigging Setups", .german: "Rigging-Einstellungen", .french: "Configs. de gréement", .spanish: "Configs. de aparejo", .italian: "Configurazioni rigging", .chineseSimplified: "装备设置列表", .korean: "리깅 설정 목록"],
        "Boat Rigging Profile": [.japanese: "艇・オール設定", .english: "Rigging Profile", .german: "Rigging-Profil", .french: "Profil de gréement", .spanish: "Perfil de aparejo", .italian: "Profilo rigging", .chineseSimplified: "艇与桨设置", .korean: "보트 리깅 프로파일"],
        "Sleeve Pitch": [.japanese: "スリーブピッチ", .english: "Sleeve Pitch", .german: "Hülsenneigung", .french: "Inclinaison manchon", .spanish: "Inclinación manga", .italian: "Inclinazione manica", .chineseSimplified: "套管角度", .korean: "슬리브 피치"],
        "Sleeve Pitch Highlight Description": [.japanese: "スリーブピッチ: スリーブ面に対するピッチ角（通常は0°または4°）です。", .english: "Sleeve Pitch: Angle of the sleeve face relative to the blade plane (normally 0° or 4°).", .german: "Hülsenneigung: Winkel der Hülsenfläche relativ zur Blattebene (0° oder 4°).", .french: "Manchon: Angle de la face du manchon par rapport à la pale (0° ou 4°).", .spanish: "Manga: Ángulo de la cara de la manga respecto a la pala (0° o 4°).", .italian: "Manica: Angolo della faccia della manica rispetto alla pala (0° o 4°).", .chineseSimplified: "套管角度: 套管面相对桨叶平面的角度（通常为0°或4°）。", .korean: "슬리브 피치: 블레이드 면에 대한 슬리브 면의 각도(보통 0° 또는 4°)."],
        "Footplate Angle": [.japanese: "フットプレート角度", .english: "Footplate Angle", .german: "Fußbrettwinkel", .french: "Angle repose-pieds", .spanish: "Ángulo reposapiés", .italian: "Angolo pedaliera", .chineseSimplified: "脚踏板角度", .korean: "풋플레이트 각도"],
        "Footplate Height": [.japanese: "ヒールデプス", .english: "Heel Depth", .german: "Fersentiefe", .french: "Profondeur talon", .spanish: "Profundidad talón", .italian: "Profondità tallone", .chineseSimplified: "脚踏板高度", .korean: "힐 뎁스"],
        "Footplate Angle Highlight Description": [.japanese: "フットプレート角度: フットプレート(靴)の水平面に対する傾き（通常38°〜45°）です。", .english: "Footplate Angle: Angle of the footplate/shoes relative to horizontal (typically 38°-45°).", .german: "Fußbrettwinkel: Winkel des Fußbretts zur Horizontale (38°-45°).", .french: "Angle: Inclinaison du repose-pieds par rapport à l'horizontal (38°-45°).", .spanish: "Ángulo: Inclinación del reposapiés respecto a horizontal (38°-45°).", .italian: "Angolo: Inclinazione della pedaliera rispetto all'orizzontale (38°-45°).", .chineseSimplified: "脚踏板角度: 脚踏板相对水平面的倾斜角（通常38°到45°）。", .korean: "풋플레이트 각도: 수평면에 대한 풋플레이트(신발)의 기울기(보통 38°~45°)."],
        "Footplate Height Highlight Description": [.japanese: "ヒールデプス: シート面からヒールカップ(かかと受け)底面までの垂直方向の深さです。(平均値は10〜18cmです。)", .english: "Heel Depth: Vertical depth from seat plane to bottom of heels (typical average is 10-18 cm).", .german: "Fersentiefe: Vertikale Tiefe von Sitzfläche bis Fersenboden (10-18 cm).", .french: "Profondeur: Profondeur verticale du siège au talon (10-18 cm).", .spanish: "Profundidad: Profundidad vertical del asiento al talón (10-18 cm).", .italian: "Profondità: Profondità verticale dal piano del sedile al tallone (10-18 cm).", .chineseSimplified: "踵深度: 从座面到脚跟托底部的垂直深度（平均10~18cm）。", .korean: "힐 뎁스: 시트 면에서 힐컵 바닥까지의 수직 깊이(평균 10~18cm)."],
        "Footplate": [.japanese: "フットプレート", .english: "Footplate", .german: "Fußbrett", .french: "Repose-pieds", .spanish: "Reposapiés", .italian: "Pedaliera", .chineseSimplified: "脚踏板", .korean: "풋플레이트"],
        "Lateral Pitch": [.japanese: "ラテラルピッチ", .english: "Lateral Pitch", .german: "Laterale Neigung", .french: "Inclinaison latérale", .spanish: "Inclinación lateral", .italian: "Inclinazione laterale", .chineseSimplified: "侧向角度", .korean: "래터럴 피치"],
        "Grip Diameter": [.japanese: "グリップ径", .english: "Grip Diameter", .german: "Griffdurchmesser", .french: "Diamètre de poignée", .spanish: "Diámetro de empuñadura", .italian: "Diametro della maniglia", .chineseSimplified: "握把直径", .korean: "그립 지름"],
        "Lateral Pitch Highlight Description": [.japanese: "ラテラルピッチ: Concept2製オールロックで使用するブッシュ（4/4、5/3、6/2、7/1）の選択値です。オールのピッチ角を微調整します。", .english: "Lateral Pitch: Concept2 oarlock bushing insert setting (4/4, 5/3, 6/2, 7/1) used to adjust the oar pitch angle.", .german: "Laterale Neigung: Concept2 Dolle-Buchse (4/4, 5/3, 6/2, 7/1) zur Ruder-Neigungsverstellung.", .french: "Latérale: Bague de dame de nage Concept2 (4/4, 5/3, 6/2, 7/1).", .spanish: "Lateral: Buje de toletara Concept2 (4/4, 5/3, 6/2, 7/1).", .italian: "Laterale: Boccola forcola Concept2 (4/4, 5/3, 6/2, 7/1).", .chineseSimplified: "侧向角: Concept2桨架衬套设置(4/4, 5/3, 6/2, 7/1)，用于调整桨角度。", .korean: "래터럴 피치: Concept2 오어락 부싱 설정(4/4, 5/3, 6/2, 7/1)으로 오어 피치 각도를 미세 조정합니다."],
        "Grip Diameter Highlight Description": [.japanese: "グリップ径: オールハンドルの握り部分の直径（通常は34mm〜37mm）です。", .english: "Grip Diameter: Diameter of the oar handle grip (typically 34mm to 37mm).", .german: "Griffdurchmesser: Durchmesser des Rudergriffs (typisch 34-37 mm).", .french: "Diamètre: Diamètre de la poignée de rame (34-37 mm).", .spanish: "Diámetro: Diámetro del mango del remo (34-37 mm).", .italian: "Diametro: Diametro della maniglia del remo (34-37 mm).", .chineseSimplified: "握把直径: 桨柄握持部分的直径（通常34mm~37mm）。", .korean: "그립 지름: 오어 핸들 그립 부분의 직경(보통 34mm~37mm)."],
        "Rigging Settings": [.japanese: "リギング設定", .english: "Rigging Settings", .german: "Rigging-Einstellungen", .french: "Paramètres de gréement", .spanish: "Configuración de aparejo", .italian: "Impostazioni rigging", .chineseSimplified: "装备设置", .korean: "리깅 설정"],
        "Show all values when idle": [.japanese: "全体の値を表示する", .english: "Show all values when idle", .german: "Alle Werte anzeigen", .french: "Afficher toutes les valeurs", .spanish: "Mostrar todos los valores", .italian: "Mostra tutti i valori", .chineseSimplified: "空闲时显示所有值", .korean: "유휴 시 모든 값 표시"],
        "Footstretch Measurement": [.japanese: "フットストレッチ計測法", .english: "Footstretch Measurement", .german: "Fußstreckung messen", .french: "Mesure extension pieds", .spanish: "Medición extensión pies", .italian: "Misurazione estensione piedi", .chineseSimplified: "脚部伸展测量方式", .korean: "풋스트레치 측정법"],
        "From Heel": [.japanese: "踵から測る", .english: "From Heel", .german: "Ab Ferse", .french: "Depuis le talon", .spanish: "Desde el talón", .italian: "Dal tallone", .chineseSimplified: "从脚跟测量", .korean: "발뒤꿈치부터 측정"],
        "From Shoe Center": [.japanese: "中心から測る", .english: "From Shoe Center", .german: "Ab Schuhmitte", .french: "Depuis le centre", .spanish: "Desde el centro", .italian: "Dal centro della scarpa", .chineseSimplified: "从鞋中心测量", .korean: "신발 중심부터 측정"],
        "Seat Position": [.japanese: "シート位置", .english: "Seat Position", .german: "Sitzposition", .french: "Position du siège", .spanish: "Posición del asiento", .italian: "Posizione del sedile", .chineseSimplified: "座位位置", .korean: "시트 위치"],
        "Seat Position Highlight Description": [.japanese: "シート位置: ピン中心線からシートまでの前後位置です。", .english: "Seat Position: Longitudinal distance from the pin centerline to the seat.", .german: "Sitzposition: Längsabstand von Pin-Mittellinie bis Sitz.", .french: "Position siège: Distance longitudinale de l'axe du pivot au siège.", .spanish: "Posición asiento: Distancia longitudinal del eje del pivote al asiento.", .italian: "Posizione sedile: Distanza longitudinale dall'asse del perno al sedile.", .chineseSimplified: "座位位置: 从销钉中心线到座位的前后距离。", .korean: "시트 위치: 핀 중심선에서 시트까지의 전후 방향 거리입니다."],
        "Customize how rigging values are displayed in the preview diagrams.": [.japanese: "プレビュー画面におけるリギング値の表示方法をカスタマイズします。", .english: "Customize how rigging values are displayed in the preview diagrams.", .german: "Anpassung der Rigging-Wertanzeige in den Vorschau-Diagrammen.", .french: "Personnaliser l'affichage des valeurs dans les diagrammes.", .spanish: "Personalizar la visualización de valores en los diagramas.", .italian: "Personalizza la visualizzazione dei valori nei diagrammi.", .chineseSimplified: "自定义预览图中装备值的显示方式。", .korean: "미리보기 다이어그램에서 리깅 값 표시 방식을 맞춤 설정합니다."],
        "Displays configured values on the diagrams even when no field is selected.": [.japanese: "編集していない時でも、艇の各パーツに設定した寸法を表示します。", .english: "Displays configured values on the diagrams even when no field is selected.", .german: "Zeigt konfigurierte Werte auch ohne aktive Auswahl an.", .french: "Affiche les valeurs même sans sélection active.", .spanish: "Muestra los valores incluso sin selección activa.", .italian: "Mostra i valori configurati anche senza selezione attiva.", .chineseSimplified: "即使未选中任何字段，也在图表上显示配置值。", .korean: "선택된 항목이 없어도 다이어그램에 설정값을 표시합니다."],
        "Select the reference point for measuring footstretch length.": [.japanese: "フットストレッチ長を測定する際の基準点を選択します。", .english: "Select the reference point for measuring footstretch length.", .german: "Referenzpunkt für Fußstreckungsmessung auswählen.", .french: "Sélectionner le point de référence pour la mesure.", .spanish: "Seleccionar el punto de referencia para medir.", .italian: "Seleziona il punto di riferimento per la misurazione.", .chineseSimplified: "选择测量脚部伸展长度的参考点。", .korean: "풋스트레치 길이 측정의 기준점을 선택합니다."],

        // MARK: - Auto Added
        "10艇": [.japanese: "10艇", .english: "10艇"],
        "1:1の接続が成立している場合リストに表示されません。": [.japanese: "1:1の接続が成立している場合リストに表示されません。", .english: "1:1の接続が成立している場合リストに表示されません。"],
        "1:1接続では重くならないはずなのでマネージャーモードの事になると思います。": [.japanese: "1:1接続では重くならないはずなのでマネージャーモードの事になると思います。", .english: "1:1接続では重くならないはずなのでマネージャーモードの事になると思います。"],
        "1:1通信時 (シングルモード)": [.japanese: "1:1通信時 (シングルモード)", .english: "1:1通信時 (シングルモード)"],
        "1:複数通信 (マネージャーモード)時": [.japanese: "1:複数通信 (マネージャーモード)時", .english: "1:複数通信 (マネージャーモード)時"],
        "1分おきに更新": [.japanese: "1分おきに更新", .english: "1分おきに更新"],
        "1列 (リスト表示)": [.japanese: "1列 (リスト表示)", .english: "1列 (リスト表示)"],
        "2列 (グリッド)": [.japanese: "2列 (グリッド)", .english: "2列 (グリッド)"],
        "2艇": [.japanese: "2艇", .english: "2艇"],
        "3列 (グリッド)": [.japanese: "3列 (グリッド)", .english: "3列 (グリッド)"],
        "8台の相互通信の成功を収めることができました。": [.japanese: "8台の相互通信の成功を収めることができました。", .english: "8台の相互通信の成功を収めることができました。"],
        "AIと対話しながら続けていても埒が明かず、": [.japanese: "AIと対話しながら続けていても埒が明かず、", .english: "AIと対話しながら続けていても埒が明かず、"],
        "Auto (1/5)": [.japanese: "Auto (1/5)", .english: "Auto (1/5)"],
        "Ave./500m": [.japanese: "Ave./500m", .english: "Ave./500m"],
        "CSV形式での記録出力": [.japanese: "CSV形式での記録出力", .english: "CSV形式での記録出力"],
        "Calories": [.japanese: "Calories", .english: "Calories"],
        "Calories Range": [.japanese: "Calories Range", .english: "Calories Range"],
        "Calories Setup": [.japanese: "Calories Setup", .english: "Calories Setup"],
        "Centerline": [.japanese: "Centerline", .english: "Centerline"],
        "Comminucation Architecture v1の作成": [.japanese: "Comminucation Architecture v1の作成", .english: "Comminucation Architecture v1の作成"],
        "Comminucation Architecture v2の適用": [.japanese: "Comminucation Architecture v2の適用", .english: "Comminucation Architecture v2の適用"],
        "Comminucation Architecture v3.1の適用": [.japanese: "Comminucation Architecture v3.1の適用", .english: "Comminucation Architecture v3.1の適用"],
        "Comminucation Architecture v4の適用": [.japanese: "Comminucation Architecture v4の適用", .english: "Comminucation Architecture v4の適用"],
        "Concept2のPM5とのコミュニケーションドキュメントを読み漁り、": [.japanese: "Concept2のPM5とのコミュニケーションドキュメントを読み漁り、", .english: "Concept2のPM5とのコミュニケーションドキュメントを読み漁り、"],
        "Concept2のRyanさん": [.japanese: "Concept2のRyanさん", .english: "Concept2のRyanさん"],
        "Configuring...": [.japanese: "Configuring...", .english: "Configuring..."],
        "Connected · RowErg": [.japanese: "Connected · RowErg", .english: "Connected · RowErg"],
        "Current Location": [.japanese: "Current Location", .english: "Current Location"],
        "Diff:": [.japanese: "Diff:", .english: "Diff:"],
        "Don't Save": [.japanese: "Don't Save", .english: "Don't Save"],
        "Erg Practice": [.japanese: "Erg Practice", .english: "Erg Practice"],
        "ErgDataからのアップデートか、USBケーブルを用いて更新してください。": [.japanese: "ErgDataからのアップデートか、USBケーブルを用いて更新してください。", .english: "ErgDataからのアップデートか、USBケーブルを用いて更新してください。"],
        "Explanation of actions available on this screen.": [.japanese: "Explanation of actions available on this screen.", .english: "Explanation of actions available on this screen."],
        "Force Curve": [.japanese: "Force Curve", .english: "Force Curve"],
        "Force Curve の表示": [.japanese: "Force Curve の表示", .english: "Force Curve の表示"],
        "ForceCurveの可視化やゴーストレース機能、Stravaとの連携（準備中）など、より深いパフォーマンス分析が可能になります。個人アスリートに最適なプランです。": [.japanese: "ForceCurveの可視化やゴーストレース機能、Stravaとの連携（準備中）など、より深いパフォーマンス分析が可能になります。個人アスリートに最適なプランです。", .english: "ForceCurveの可視化やゴーストレース機能、Stravaとの連携（準備中）など、より深いパフォーマンス分析が可能になります。個人アスリートに最適なプランです。"],
        "ForceCurveの実装。": [.japanese: "ForceCurveの実装。", .english: "ForceCurveの実装。"],
        "GPSレート計の代わりとなる、": [.japanese: "GPSレート計の代わりとなる、", .english: "GPSレート計の代わりとなる、"],
        "GPSレート計は、艇速やストロークテンポなどの重要な指標をリアルタイムで計測できる便利なツールですが、": [.japanese: "GPSレート計は、艇速やストロークテンポなどの重要な指標をリアルタイムで計測できる便利なツールですが、", .english: "GPSレート計は、艇速やストロークテンポなどの重要な指標をリアルタイムで計測できる便利なツールですが、"],
        "Ghost": [.japanese: "Ghost", .english: "Ghost"],
        "Ghostとの差:": [.japanese: "Ghostとの差:", .english: "Ghostとの差:"],
        "Heel Depth": [.japanese: "Heel Depth", .english: "Heel Depth"],
        "Height": [.japanese: "Height", .english: "Height"],
        "Help": [.japanese: "Help", .english: "Help"],
        "H先生": [.japanese: "H先生", .english: "H先生"],
        "Interval Calories": [.japanese: "Interval Calories", .english: "Interval Calories"],
        "Interval Setup": [.japanese: "Interval Setup", .english: "Interval Setup"],
        "Iコーチ": [.japanese: "Iコーチ", .english: "Iコーチ"],
        "Lateral Pitch (Rear View)": [.japanese: "Lateral Pitch (Rear View)", .english: "Lateral Pitch (Rear View)"],
        "Manage Teammates": [.japanese: "Manage Teammates", .english: "Manage Teammates"],
        "Manager Dashboard Help": [.japanese: "Manager Dashboard Help", .english: "Manager Dashboard Help"],
        "Manager Plan 共有申請": [.japanese: "Manager Plan 共有申請", .english: "Manager Plan 共有申請"],
        "Manager Plan共有": [.japanese: "Manager Plan共有", .english: "Manager Plan共有"],
        "Managerプランの共有を要求しています": [.japanese: "Managerプランの共有を要求しています", .english: "Managerプランの共有を要求しています"],
        "Managerプランをチームメンバーに共有します。": [.japanese: "Managerプランをチームメンバーに共有します。", .english: "Managerプランをチームメンバーに共有します。"],
        "Manual": [.japanese: "Manual", .english: "Manual"],
        "Min duration is 20s": [.japanese: "Min duration is 20s", .english: "Min duration is 20s"],
        "NFC": [.japanese: "NFC", .english: "NFC"],
        "No Active Rigging Setup": [.japanese: "No Active Rigging Setup", .english: "No Active Rigging Setup"],
        "No detailed data available": [.japanese: "No detailed data available", .english: "No detailed data available"],
        "OK": [.japanese: "OK", .english: "OK"],
        "Oar": [.japanese: "Oar", .english: "Oar"],
        "O先生": [.japanese: "O先生", .english: "O先生"],
        "PM5 編集": [.japanese: "PM5 編集", .english: "PM5 編集"],
        "PM5 複数台同時接続": [.japanese: "PM5 複数台同時接続", .english: "PM5 複数台同時接続"],
        "PM5との通信やUIデザインについて": [.japanese: "PM5との通信やUIデザインについて", .english: "PM5との通信やUIデザインについて"],
        "PM5と接続し、屋外だけでなく屋内での記録ができるようにすると思い立ったのは、2025/12/20のことでした。": [.japanese: "PM5と接続し、屋外だけでなく屋内での記録ができるようにすると思い立ったのは、2025/12/20のことでした。", .english: "PM5と接続し、屋外だけでなく屋内での記録ができるようにすると思い立ったのは、2025/12/20のことでした。"],
        "PM5にデータ送信成功": [.japanese: "PM5にデータ送信成功", .english: "PM5にデータ送信成功"],
        "PM5のカスタムネームや表示上の並び替えができます。ダッシュボードやレースビュー時に便利な機能です。": [.japanese: "PM5のカスタムネームや表示上の並び替えができます。ダッシュボードやレースビュー時に便利な機能です。", .english: "PM5のカスタムネームや表示上の並び替えができます。ダッシュボードやレースビュー時に便利な機能です。"],
        "PM5の名前/順番の変更が可能に。": [.japanese: "PM5の名前/順番の変更が可能に。", .english: "PM5の名前/順番の変更が可能に。"],
        "PM5の設定->ファームウェアバージョンを確認してください。": [.japanese: "PM5の設定->ファームウェアバージョンを確認してください。", .english: "PM5の設定->ファームウェアバージョンを確認してください。"],
        "PM5デバイス一覧": [.japanese: "PM5デバイス一覧", .english: "PM5デバイス一覧"],
        "PM5側でConnectボタンを押し、アプリの画面に表示されたPM5 ID（例: 430665873）と合致するものを選択します。": [.japanese: "PM5側でConnectボタンを押し、アプリの画面に表示されたPM5 ID（例: 430665873）と合致するものを選択します。", .english: "PM5側でConnectボタンを押し、アプリの画面に表示されたPM5 ID（例: 430665873）と合致するものを選択します。"],
        "PM5編集": [.japanese: "PM5編集", .english: "PM5編集"],
        "PM5複数台同時接続機能に加え、最大1名のメンバーにプランを共有できます。チーム全員でデータを共有し、練習の効率化と記録管理を一元化できます。": [.japanese: "PM5複数台同時接続機能に加え、最大1名のメンバーにプランを共有できます。チーム全員でデータを共有し、練習の効率化と記録管理を一元化できます。", .english: "In addition to the multi-device connection feature for PM5, you can share the plan with up to 1 member. The whole team can share data, streamline practice, and centralize record management."],
        "Pitch (Side View)": [.japanese: "Pitch (Side View)", .english: "Pitch (Side View)"],
        "Pro,Manager,Team,MAXの課金プランを追加": [.japanese: "Pro,Manager,Team,MAXの課金プランを追加", .english: "Pro,Manager,Team,MAXの課金プランを追加"],
        "Profile Info": [.japanese: "Profile Info", .english: "Profile Info"],
        "QAコーナーに移る": [.japanese: "QAコーナーに移る", .english: "QAコーナーに移る"],
        "Resetting...": [.japanese: "Resetting...", .english: "Resetting..."],
        "Rest: ": [.japanese: "Rest: ", .english: "Rest: "],
        "Results Saved": [.japanese: "Results Saved", .english: "Results Saved"],
        "RowModeの横向き制御機構を更新": [.japanese: "RowModeの横向き制御機構を更新", .english: "RowModeの横向き制御機構を更新"],
        "RowPilot プランを選ぶ": [.japanese: "RowPilot プランを選ぶ", .english: "RowPilot プランを選ぶ"],
        "RowPilotの中核となる基本的な機能を使用できます。潮汐情報の確認やGPSレート計、PM5との1:1接続など、日常のトレーニングに必要な機能を揃えています。": [.japanese: "RowPilotの中核となる基本的な機能を使用できます。潮汐情報の確認やGPSレート計、PM5との1:1接続など、日常のトレーニングに必要な機能を揃えています。", .english: "RowPilotの中核となる基本的な機能を使用できます。潮汐情報の確認やGPSレート計、PM5との1:1接続など、日常のトレーニングに必要な機能を揃えています。"],
        "RowPilotの基本機能やPM5との通信方法についてのガイドです。": [.japanese: "RowPilotの基本機能やPM5との通信方法についてのガイドです。", .english: "RowPilotの基本機能やPM5との通信方法についてのガイドです。"],
        "RowPilotの生まれた背景": [.japanese: "RowPilotの生まれた背景", .english: "RowPilotの生まれた背景"],
        "RowPilotは、ボート競技における情報の非対称性をなくし、": [.japanese: "RowPilotは、ボート競技における情報の非対称性をなくし、", .english: "RowPilotは、ボート競技における情報の非対称性をなくし、"],
        "RowPilotは、部活で使用するGPSレート計が不足していることを解決するために開発が始まりました。": [.japanese: "RowPilotは、部活で使用するGPSレート計が不足していることを解決するために開発が始まりました。", .english: "RowPilotは、部活で使用するGPSレート計が不足していることを解決するために開発が始まりました。"],
        "RowPilotは誕生しました。": [.japanese: "RowPilotは誕生しました。", .english: "RowPilotは誕生しました。"],
        "RowPilotを支えてくれた人々": [.japanese: "RowPilotを支えてくれた人々", .english: "RowPilotを支えてくれた人々"],
        "RowPilot内の文字を英語に変更できるように": [.japanese: "RowPilot内の文字を英語に変更できるように", .english: "RowPilot内の文字を英語に変更できるように"],
        "SOS機能の大幅追加": [.japanese: "SOS機能の大幅追加", .english: "SOS機能の大幅追加"],
        "SOS機能の追加・利用規約の作成": [.japanese: "SOS機能の追加・利用規約の作成", .english: "SOS機能の追加・利用規約の作成"],
        "Save Workout": [.japanese: "Save Workout", .english: "Save Workout"],
        "Scan PM5": [.japanese: "Scan PM5", .english: "Scan PM5"],
        "Seat": [.japanese: "Seat", .english: "Seat"],
        "Span": [.japanese: "Span", .english: "Span"],
        "Split Calories": [.japanese: "Split Calories", .english: "Split Calories"],
        "Split Distance": [.japanese: "Split Distance", .english: "Split Distance"],
        "Split Time": [.japanese: "Split Time", .english: "Split Time"],
        "SplitMeterの指定が可能に": [.japanese: "SplitMeterの指定が可能に", .english: "SplitMeterの指定が可能に"],
        "Spread": [.japanese: "Spread", .english: "Spread"],
        "Start rowing to see force curve": [.japanese: "Start rowing to see force curve", .english: "Start rowing to see force curve"],
        "Strava同期 (準備中)": [.japanese: "Strava同期 (準備中)", .english: "Strava同期 (準備中)"],
        "S先生": [.japanese: "S先生", .english: "S先生"],
        "Tap to configure boat & oars": [.japanese: "Tap to configure boat & oars", .english: "Tap to configure boat & oars"],
        "Team / MAXユーザーから共有された8文字のコード": [.japanese: "Team / MAXユーザーから共有された8文字のコード", .english: "Team / MAXユーザーから共有された8文字のコード"],
        "Team Join": [.japanese: "チーム参加", .english: "Team Join", .german: "Team beitreten", .french: "Rejoindre l'équipe", .spanish: "Unirse al equipo", .italian: "Unisciti al team", .chineseSimplified: "加入团队", .korean: "팀 가입"],
        "Team Management": [.japanese: "チーム管理", .english: "Team Management", .german: "Teamverwaltung", .french: "Gestion d'équipe", .spanish: "Gestión de equipo", .italian: "Gestione team", .chineseSimplified: "团队管理", .korean: "팀 관리"],
        "Team/MAXユーザーから招待コードをもらう": [.japanese: "Team/MAXユーザーから招待コードをもらう", .english: "Team/MAXユーザーから招待コードをもらう"],
        "Team/MAXユーザーのコードを入力してManagerプランを利用": [.japanese: "Team/MAXユーザーのコードを入力してManagerプランを利用", .english: "Team/MAXユーザーのコードを入力してManagerプランを利用"],
        "TideViewの横向き対応": [.japanese: "TideViewの横向き対応", .english: "TideViewの横向き対応"],
        "Variable Interval Communication Architecture v1の作成": [.japanese: "Variable Interval Communication Architecture v1の作成", .english: "Variable Interval Communication Architecture v1の作成"],
        "Workout Menu": [.japanese: "Workout Menu", .english: "Workout Menu"],
        "Would you like to save this workout as an indoor workout?": [.japanese: "Would you like to save this workout as an indoor workout?", .english: "Would you like to save this workout as an indoor workout?"],
        "You": [.japanese: "You", .english: "You"],
        "iPad版ではRowModeを使用できません": [.japanese: "iPad版ではRowModeを使用できません", .english: "iPad版ではRowModeを使用できません"],
        "iPhoneを艇に装着して使用してください": [.japanese: "iPhoneを艇に装着して使用してください", .english: "iPhoneを艇に装着して使用してください"],
        "redditのユーザー": [.japanese: "redditのユーザー", .english: "redditのユーザー"],
        "s/m": [.japanese: "s/m", .english: "s/m"],
        "※ Manager Plan共有コードとは別のコードです": [.japanese: "※ Manager Plan共有コードとは別のコードです", .english: "※ Manager Plan共有コードとは別のコードです"],
        "※これを利用するにはRowPilot Managerのサブスクリプション登録が必要です。": [.japanese: "※これを利用するにはRowPilot Managerのサブスクリプション登録が必要です。", .english: "※これを利用するにはRowPilot Managerのサブスクリプション登録が必要です。"],
        "ℹ️ Manager Plan共有との違い": [.japanese: "ℹ️ Manager Plan共有との違い", .english: "ℹ️ Manager Plan共有との違い"],
        "⚠️ 申請する前に、上のフィールドに表示名を入力してください。この名前がオーナーに表示されます。": [.japanese: "⚠️ 申請する前に、上のフィールドに表示名を入力してください。この名前がオーナーに表示されます。", .english: "⚠️ 申請する前に、上のフィールドに表示名を入力してください。この名前がオーナーに表示されます。"],
        "⚠️ 申請する前に、上のフィールドに表示名を入力してください。この名前が顧問に表示されます。": [.japanese: "⚠️ 申請する前に、上のフィールドに表示名を入力してください。この名前が顧問に表示されます。", .english: "⚠️ 申請する前に、上のフィールドに表示名を入力してください。この名前が顧問に表示されます。"],
        "「PM5をスキャン」を押します。": [.japanese: "「PM5をスキャン」を押します。", .english: "「PM5をスキャン」を押します。"],
        "「PM5設定」ボタン": [.japanese: "「PM5設定」ボタン", .english: "「PM5設定」ボタン"],
        "「もう一度」ボタン": [.japanese: "「もう一度」ボタン", .english: "「もう一度」ボタン"],
        "「次へ→」を選択し、単一距離か単一時間ワークアウトを設定します。対応レンジ内で距離・時間を設定し送信します(送信台数に応じて少し時間がかかります)。": [.japanese: "「次へ→」を選択し、単一距離か単一時間ワークアウトを設定します。対応レンジ内で距離・時間を設定し送信します(送信台数に応じて少し時間がかかります)。", .english: "「次へ→」を選択し、単一距離か単一時間ワークアウトを設定します。対応レンジ内で距離・時間を設定し送信します(送信台数に応じて少し時間がかかります)。"],
        "「設定」ボタン": [.japanese: "「設定」ボタン", .english: "「設定」ボタン"],
        "あなたのトレーニングを、次のステージへ。": [.japanese: "あなたのトレーニングを、次のステージへ。", .english: "あなたのトレーニングを、次のステージへ。"],
        "こうして、": [.japanese: "こうして、", .english: "こうして、"],
        "こうして皆さんの支えがあって、": [.japanese: "こうして皆さんの支えがあって、", .english: "こうして皆さんの支えがあって、"],
        "このアプリが完成するまでには、本当にたくさんの人が関わってくれました。": [.japanese: "このアプリが完成するまでには、本当にたくさんの人が関わってくれました。", .english: "このアプリが完成するまでには、本当にたくさんの人が関わってくれました。"],
        "このアプリの開発には約1年かかっています。手を動かした時間だけでも、ゆうに半年を超えます。": [.japanese: "このアプリの開発には約1年かかっています。手を動かした時間だけでも、ゆうに半年を超えます。", .english: "このアプリの開発には約1年かかっています。手を動かした時間だけでも、ゆうに半年を超えます。"],
        "このアプリは、たまたまパソコンがある環境だけを持ち合わせた、プログラミングについてはほとんど知らない高校生が、AIとともに興味と好奇心だけで作り上げたものです。": [.japanese: "このアプリは、たまたまパソコンがある環境だけを持ち合わせた、プログラミングについてはほとんど知らない高校生が、AIとともに興味と好奇心だけで作り上げたものです。", .english: "このアプリは、たまたまパソコンがある環境だけを持ち合わせた、プログラミングについてはほとんど知らない高校生が、AIとともに興味と好奇心だけで作り上げたものです。"],
        "このアプリは完成しました。": [.japanese: "このアプリは完成しました。", .english: "このアプリは完成しました。"],
        "このコードをチームメンバーに共有してください。\nメンバーが入力するとチーム参加申請が届きます。": [.japanese: "このコードをチームメンバーに共有してください。\nメンバーが入力するとチーム参加申請が届きます。", .english: "このコードをチームメンバーに共有してください。\nメンバーが入力するとチーム参加申請が届きます。"],
        "このコードをチームメンバーに共有してください。\nメンバーが入力すると共有申請が届きます。": [.japanese: "このコードをチームメンバーに共有してください。\nメンバーが入力すると共有申請が届きます。", .english: "このコードをチームメンバーに共有してください。\nメンバーが入力すると共有申請が届きます。"],
        "この名前がオーナーに表示されます。": [.japanese: "この名前がオーナーに表示されます。", .english: "この名前がオーナーに表示されます。"],
        "この名前が顧問に表示されます。": [.japanese: "この名前が顧問に表示されます。", .english: "この名前が顧問に表示されます。"],
        "これほどの長期間、モチベーションなしに動き続けるのは、ごく一部の人間でない限り不可能です。": [.japanese: "これほどの長期間、モチベーションなしに動き続けるのは、ごく一部の人間でない限り不可能です。", .english: "これほどの長期間、モチベーションなしに動き続けるのは、ごく一部の人間でない限り不可能です。"],
        "さらに、顧問の先生に頼めばローエルゴを長期間貸してもらえたり、海外のConcept2のエンジニアにメールすると丁寧に返信・解説してもらえたりと、これ以上ないほど恵まれた環境にいます。": [.japanese: "さらに、顧問の先生に頼めばローエルゴを長期間貸してもらえたり、海外のConcept2のエンジニアにメールすると丁寧に返信・解説してもらえたりと、これ以上ないほど恵まれた環境にいます。", .english: "さらに、顧問の先生に頼めばローエルゴを長期間貸してもらえたり、海外のConcept2のエンジニアにメールすると丁寧に返信・解説してもらえたりと、これ以上ないほど恵まれた環境にいます。"],
        "しかし、BluetoothでPM5と接続することは容易ではありませんでした。": [.japanese: "しかし、BluetoothでPM5と接続することは容易ではありませんでした。", .english: "しかし、BluetoothでPM5と接続することは容易ではありませんでした。"],
        "しかし、環境があるだけではこのアプリは生まれませんでした。": [.japanese: "しかし、環境があるだけではこのアプリは生まれませんでした。", .english: "しかし、環境があるだけではこのアプリは生まれませんでした。"],
        "すると、驚くべきことに": [.japanese: "すると、驚くべきことに", .english: "すると、驚くべきことに"],
        "そうしてRowPilotは、単なる計測アプリではなくなっていきました。": [.japanese: "そうしてRowPilotは、単なる計測アプリではなくなっていきました。", .english: "そうしてRowPilotは、単なる計測アプリではなくなっていきました。"],
        "そうして、2/12に初めてPM5にトレーニングメニューを送ることができ、": [.japanese: "そうして、2/12に初めてPM5にトレーニングメニューを送ることができ、", .english: "そうして、2/12に初めてPM5にトレーニングメニューを送ることができ、"],
        "そうして続けることで、誰かの役に立つ新しい仕組みや、今までになかったアイデアが生まれるはずです。": [.japanese: "そうして続けることで、誰かの役に立つ新しい仕組みや、今までになかったアイデアが生まれるはずです。", .english: "そうして続けることで、誰かの役に立つ新しい仕組みや、今までになかったアイデアが生まれるはずです。"],
        "そこで、各クルーが持っているスマートフォンを使って": [.japanese: "そこで、各クルーが持っているスマートフォンを使って", .english: "そこで、各クルーが持っているスマートフォンを使って"],
        "そして、": [.japanese: "そして、", .english: "そして、"],
        "そして、その「何か」をどうか大切にしてください。": [.japanese: "そして、その「何か」をどうか大切にしてください。", .english: "そして、その「何か」をどうか大切にしてください。"],
        "そして、データ取得の際に手助けをしてくれた、": [.japanese: "そして、データ取得の際に手助けをしてくれた、", .english: "そして、データ取得の際に手助けをしてくれた、"],
        "そして仮にこのような環境になかったとしても、ローイング関連の部活に入り、技術マネージャーという立場を経験していれば、規模は違えど似たようなアプリは作っていたと思います。": [.japanese: "そして仮にこのような環境になかったとしても、ローイング関連の部活に入り、技術マネージャーという立場を経験していれば、規模は違えど似たようなアプリは作っていたと思います。", .english: "そして仮にこのような環境になかったとしても、ローイング関連の部活に入り、技術マネージャーという立場を経験していれば、規模は違えど似たようなアプリは作っていたと思います。"],
        "その他の機能（Practice, Tide等）は\niPadでもご利用いただけます": [.japanese: "その他の機能（Practice, Tide等）は\niPadでもご利用いただけます", .english: "その他の機能（Practice, Tide等）は\niPadでもご利用いただけます"],
        "それから1ヶ月後には、9台のPM5に同時にトレーニングメニューを送信し、": [.japanese: "それから1ヶ月後には、9台のPM5に同時にトレーニングメニューを送信し、", .english: "それから1ヶ月後には、9台のPM5に同時にトレーニングメニューを送信し、"],
        "それでも解決しない場合はConcept2に連絡してください。": [.japanese: "それでも解決しない場合はConcept2に連絡してください。", .english: "それでも解決しない場合はConcept2に連絡してください。"],
        "そんな時は、成功した時の情景を強くイメージしてみてください。きっとそこに向かうモチベーションが湧いてきます。": [.japanese: "そんな時は、成功した時の情景を強くイメージしてみてください。きっとそこに向かうモチベーションが湧いてきます。", .english: "そんな時は、成功した時の情景を強くイメージしてみてください。きっとそこに向かうモチベーションが湧いてきます。"],
        "はい、許可する": [.japanese: "はい、許可する", .english: "はい、許可する"],
        "まず、PM5との通信について全くわからない時から支えてくださった": [.japanese: "まず、PM5との通信について全くわからない時から支えてくださった", .english: "まず、PM5との通信について全くわからない時から支えてくださった"],
        "まずは基本機能から": [.japanese: "まずは基本機能から", .english: "まずは基本機能から"],
        "また、UI面でも苦労しました。": [.japanese: "また、UI面でも苦労しました。", .english: "また、UI面でも苦労しました。"],
        "また、改善案を出してくれた": [.japanese: "また、改善案を出してくれた", .english: "また、改善案を出してくれた"],
        "もう一度": [.japanese: "もう一度", .english: "もう一度"],
        "もう一度 (ロック中)": [.japanese: "もう一度 (ロック中)", .english: "もう一度 (ロック中)"],
        "もちろんしんどいこともあります。": [.japanese: "もちろんしんどいこともあります。", .english: "もちろんしんどいこともあります。"],
        "より多くの人が使いやすいように工夫しました。": [.japanese: "より多くの人が使いやすいように工夫しました。", .english: "より多くの人が使いやすいように工夫しました。"],
        "アップデート情報": [.japanese: "アップデート情報", .english: "アップデート情報"],
        "インポート": [.japanese: "インポート", .english: "インポート"],
        "エラー": [.japanese: "エラー", .english: "エラー"],
        "オーナーが承認すると自動でManagerプランが適用される": [.japanese: "オーナーが承認すると自動でManagerプランが適用される", .english: "オーナーが承認すると自動でManagerプランが適用される"],
        "カードの表示サイズ": [.japanese: "カードの表示サイズ", .english: "カードの表示サイズ"],
        "キャンセル": [.japanese: "キャンセル", .english: "キャンセル"],
        "キャンセル後も有効期限まで利用できます。": [.japanese: "キャンセル後も有効期限まで利用できます。", .english: "キャンセル後も有効期限まで利用できます。"],
        "クルーメンバーを記録": [.japanese: "クルーメンバーを記録", .english: "クルーメンバーを記録"],
        "クルー名": [.japanese: "クルー名", .english: "クルー名"],
        "クルー情報を削除": [.japanese: "クルー情報を削除", .english: "クルー情報を削除"],
        "クルー編集": [.japanese: "クルー編集", .english: "クルー編集"],
        "コックス": [.japanese: "コックス", .english: "コックス"],
        "コードを入力して「チーム参加を申請する」をタップ": [.japanese: "コードを入力して「チーム参加を申請する」をタップ", .english: "コードを入力して「チーム参加を申請する」をタップ"],
        "コードを入力して「共有を申請する」をタップ": [.japanese: "コードを入力して「共有を申請する」をタップ", .english: "コードを入力して「共有を申請する」をタップ"],
        "サマリー情報": [.japanese: "サマリー情報", .english: "サマリー情報"],
        "タグ": [.japanese: "タグ", .english: "タグ"],
        "ダッシュボード画面にてスマホを横倒しにするとレースをしているような見た目に変更することができます。2000mTTや練習でレース練習をする際におすすめです。": [.japanese: "ダッシュボード画面にてスマホを横倒しにするとレースをしているような見た目に変更することができます。2000mTTや練習でレース練習をする際におすすめです。", .english: "ダッシュボード画面にてスマホを横倒しにするとレースをしているような見た目に変更することができます。2000mTTや練習でレース練習をする際におすすめです。"],
        "チームに参加する": [.japanese: "チームに参加する", .english: "Join Team"],
        "チームのTeam / MAXユーザーから発行された\n招待コードを入力してください": [.japanese: "チームのTeam / MAXユーザーから発行された\n招待コードを入力してください", .english: "Enter the invite code issued by your team's Team / MAX owner or admin."],
        "チームへの参加を申請しています": [.japanese: "チームへの参加を申請しています", .english: "Team join request pending"],
        "チームへの参加申請を管理し、練習記録を確認します。": [.japanese: "チームへの参加申請を管理し、練習記録を確認します。", .english: "Manage team join requests and review shared workout records."],
        "チームメンバー": [.japanese: "チームメンバー", .english: "Team Members"],
        "チームメンバーはまだいません": [.japanese: "チームメンバーはまだいません", .english: "No team members yet"],
        "チーム全体で高め合える文化を広げていきたいと考えています。": [.japanese: "チーム全体で高め合える文化を広げていきたいと考えています。", .english: "Building a culture where the whole team pushes each other forward."],
        "チーム全員で使える": [.japanese: "チーム全員で使える", .english: "Available for the whole team"],
        "チーム参加はManagerプランの共有とは異なります。チーム参加では、あなたの練習記録が顧問の端末に配信されます。Managerプランの機能が共有されるわけではありません。": [.japanese: "チーム参加はManagerプランの共有とは異なります。チーム参加では、あなたの練習記録が顧問の端末に配信されます。Managerプランの機能が共有されるわけではありません。", .english: "Joining a team shares your workout records with the team rather than unlocking Manager features."],
        "チーム参加を申請する": [.japanese: "チーム参加を申請する", .english: "Request to Join Team"],
        "チーム参加申請": [.japanese: "チーム参加申請", .english: "Team Join Request"],
        "チーム招待コード": [.japanese: "チーム招待コード", .english: "Team Invite Code"],
        "チーム招待コードをリセットすると、現在の全チームメンバーが削除されます。\nこの操作は取り消せません。\n\n※ リセットは1週間に1回のみ可能です。": [.japanese: "チーム招待コードをリセットすると、現在の全チームメンバーが削除されます。\nこの操作は取り消せません。\n\n※ リセットは1週間に1回のみ可能です。", .english: "Resetting the team invite code invalidates the current code."],
        "チーム招待コードを入力": [.japanese: "チーム招待コードを入力", .english: "Enter Team Invite Code"],
        "チーム管理": [.japanese: "チーム管理", .english: "Team Management"],
        "メンバー管理・共有記録": [.japanese: "メンバー管理・共有記録", .english: "Members & Shared Records"],
        "データ取得スピード (Hz)": [.japanese: "データ取得スピード (Hz)", .english: "データ取得スピード (Hz)"],
        "データ送信中のUIを変更": [.japanese: "データ送信中のUIを変更", .english: "データ送信中のUIを変更"],
        "ドラッグで並び替え、テキストをタップして名前を変更できます。名前を空にするとBLE名に戻ります。": [.japanese: "ドラッグで並び替え、テキストをタップして名前を変更できます。名前を空にするとBLE名に戻ります。", .english: "ドラッグで並び替え、テキストをタップして名前を変更できます。名前を空にするとBLE名に戻ります。"],
        "ネットワーク接続を確認して\nもう一度お試しください": [.japanese: "ネットワーク接続を確認して\nもう一度お試しください", .english: "Please check your network connection\nand try again."],
        "バックアップから復元。": [.japanese: "バックアップから復元。", .english: "バックアップから復元。"],
        "バージョン178以前では恐らく動作しません。": [.japanese: "バージョン178以前では恐らく動作しません。", .english: "バージョン178以前では恐らく動作しません。"],
        "バージョン履歴": [.japanese: "バージョン履歴", .english: "Version History"],
        "パフォーマンス": [.japanese: "パフォーマンス", .english: "Performance"],
        "プランについて": [.japanese: "プランについて", .english: "About Plans"],
        "プランの共有 (最大1名)": [.japanese: "プランの共有 (最大1名)", .english: "Plan sharing (up to 1 member)"],
        "プランの共有 (最大3名)": [.japanese: "プランの共有 (最大3名)", .english: "Plan sharing (up to 3 members)"],
        "プレビュー": [.japanese: "プレビュー", .english: "Preview"],
        "プロコーチのための最高峰": [.japanese: "プロコーチのための最高峰", .english: "プロコーチのための最高峰"],
        "ペース:": [.japanese: "ペース:", .english: "Pace:"],
        "ペースメーカー設定": [.japanese: "ペースメーカー設定", .english: "Pacemaker Settings"],
        "ペース入力": [.japanese: "ペース入力", .english: "Enter Pace"],
        "ボート部だけでなくローイングに関わるすべての人が使いやすいアプリを目指して": [.japanese: "ボート部だけでなくローイングに関わるすべての人が使いやすいアプリを目指して", .english: "ボート部だけでなくローイングに関わるすべての人が使いやすいアプリを目指して"],
        "ボート部の先輩方や友人たち。": [.japanese: "ボート部の先輩方や友人たち。", .english: "ボート部の先輩方や友人たち。"],
        "ボート部員たち。": [.japanese: "ボート部員たち。", .english: "ボート部員たち。"],
        "ボート部員全員が使いやすいアプリにしたいと考え直し、": [.japanese: "ボート部員全員が使いやすいアプリにしたいと考え直し、", .english: "ボート部員全員が使いやすいアプリにしたいと考え直し、"],
        "マネージャーモード(複数台通信機能)の追加": [.japanese: "マネージャーモード(複数台通信機能)の追加", .english: "マネージャーモード(複数台通信機能)の追加"],
        "マネージャーモードにおける通信の不安定さを低減": [.japanese: "マネージャーモードにおける通信の不安定さを低減", .english: "マネージャーモードにおける通信の不安定さを低減"],
        "マネージャーモードにおける通信アーキテクチャを規定化し刷新": [.japanese: "マネージャーモードにおける通信アーキテクチャを規定化し刷新", .english: "マネージャーモードにおける通信アーキテクチャを規定化し刷新"],
        "マネージャーモードのUI追加": [.japanese: "マネージャーモードのUI追加", .english: "マネージャーモードのUI追加"],
        "マネージャーモードを選択後、PM5をスキャンします。": [.japanese: "マネージャーモードを選択後、PM5をスキャンします。", .english: "マネージャーモードを選択後、PM5をスキャンします。"],
        "メモ": [.japanese: "メモ", .english: "Notes"],
        "メンバーが練習を記録すると\n自動的にここに表示されます": [.japanese: "メンバーが練習を記録すると\n自動的にここに表示されます", .english: "Member workouts will automatically\nappear here once recorded."],
        "メンバーの練習記録をリアルタイムで管理": [.japanese: "メンバーの練習記録をリアルタイムで管理", .english: "Manage member workout records in real time"],
        "メンバーの記録": [.japanese: "メンバーの記録", .english: "Member Records"],
        "メンバーの記録はまだありません": [.japanese: "メンバーの記録はまだありません", .english: "No member records yet"],
        "メンバーを管理": [.japanese: "メンバーを管理", .english: "Manage Members"],
        "メートル": [.japanese: "メートル", .english: "メートル"],
        "リギングの管理": [.japanese: "リギングの管理", .english: "リギングの管理"],
        "リセット": [.japanese: "リセット", .english: "リセット"],
        "リセット時は全メンバーが削除されます • 1週間に1回のみ": [.japanese: "リセット時は全メンバーが削除されます • 1週間に1回のみ", .english: "リセット時は全メンバーが削除されます • 1週間に1回のみ"],
        "レースズーム": [.japanese: "レースズーム", .english: "レースズーム"],
        "レースズーム設定": [.japanese: "レースズーム設定", .english: "レースズーム設定"],
        "レースビュー (MAXのみ)": [.japanese: "レースビュー (MAXのみ)", .english: "レースビュー (MAXのみ)"],
        "レースビュー (高度な可視化)": [.japanese: "レースビュー (高度な可視化)", .english: "レースビュー (高度な可視化)"],
        "レースビューにおけるレーン固定やペースメーカーの追加": [.japanese: "レースビューにおけるレーン固定やペースメーカーの追加", .english: "レースビューにおけるレーン固定やペースメーカーの追加"],
        "レースビューの変更": [.japanese: "レースビューの変更", .english: "レースビューの変更"],
        "レースビューの追加。": [.japanese: "レースビューの追加。", .english: "レースビューの追加。"],
        "レーン固定": [.japanese: "レーン固定", .english: "レーン固定"],
        "ワット・予測時間・HRはデータが利用可能な場合のみ表示されます": [.japanese: "ワット・予測時間・HRはデータが利用可能な場合のみ表示されます", .english: "ワット・予測時間・HRはデータが利用可能な場合のみ表示されます"],
        "ワークアウトの内容を変更": [.japanese: "ワークアウトの内容を変更", .english: "ワークアウトの内容を変更"],
        "ワークアウトの再設定や取得スピード（Hz）の設定変更ができます。強制的にPM5のワークアウト設定がリセットされるのでワークアウト中に操作しないようにしてください。": [.japanese: "ワークアウトの再設定や取得スピード（Hz）の設定変更ができます。強制的にPM5のワークアウト設定がリセットされるのでワークアウト中に操作しないようにしてください。", .english: "ワークアウトの再設定や取得スピード（Hz）の設定変更ができます。強制的にPM5のワークアウト設定がリセットされるのでワークアウト中に操作しないようにしてください。"],
        "ワークアウト変更": [.japanese: "ワークアウト変更", .english: "ワークアウト変更"],
        "ワークアウト詳細グラフ": [.japanese: "ワークアウト詳細グラフ", .english: "ワークアウト詳細グラフ"],
        "一人ひとりの努力が可視化され、": [.japanese: "一人ひとりの努力が可視化され、", .english: "一人ひとりの努力が可視化され、"],
        "一度接続を切って確認してください。": [.japanese: "一度接続を切って確認してください。", .english: "一度接続を切って確認してください。"],
        "不変・可変インタビュー機能を追加": [.japanese: "不変・可変インタビュー機能を追加", .english: "不変・可変インタビュー機能を追加"],
        "中": [.japanese: "中", .english: "中"],
        "以下の環境で8台同時のテストを行なっていますが動作にラグは生じていません。参考程度に。": [.japanese: "以下の環境で8台同時のテストを行なっていますが動作にラグは生じていません。参考程度に。", .english: "以下の環境で8台同時のテストを行なっていますが動作にラグは生じていません。参考程度に。"],
        "任意の距離・時間を指定して送信できるように": [.japanese: "任意の距離・時間を指定して送信できるように", .english: "任意の距離・時間を指定して送信できるように"],
        "使用する全てのPM5を接続可能状態にし、使用するPM5の全てを追加します。": [.japanese: "使用する全てのPM5を接続可能状態にし、使用するPM5の全てを追加します。", .english: "使用する全てのPM5を接続可能状態にし、使用するPM5の全てを追加します。"],
        "僕が伝えたいことは、「興味を持ったことは、何でもやり続けてほしい」ということです。": [.japanese: "僕が伝えたいことは、「興味を持ったことは、何でもやり続けてほしい」ということです。", .english: "僕が伝えたいことは、「興味を持ったことは、何でもやり続けてほしい」ということです。"],
        "僕は幸いにも恵まれた環境にいます。手元にはPCがあり、AIが急速に発展してきた時代のど真ん中で生きています。": [.japanese: "僕は幸いにも恵まれた環境にいます。手元にはPCがあり、AIが急速に発展してきた時代のど真ん中で生きています。", .english: "僕は幸いにも恵まれた環境にいます。手元にはPCがあり、AIが急速に発展してきた時代のど真ん中で生きています。"],
        "共有を申請する": [.japanese: "共有を申請する", .english: "共有を申請する"],
        "共有プラン": [.japanese: "共有プラン", .english: "共有プラン"],
        "共有メンバーを管理": [.japanese: "共有メンバーを管理", .english: "共有メンバーを管理"],
        "共有中のメンバーはいません": [.japanese: "共有中のメンバーはいません", .english: "共有中のメンバーはいません"],
        "再試行": [.japanese: "再試行", .english: "再試行"],
        "利用中": [.japanese: "利用中", .english: "利用中"],
        "削除": [.japanese: "削除", .english: "削除"],
        "削除する": [.japanese: "削除する", .english: "削除する"],
        "動作確認環境:iPhone12, iOS26.2 / iPhone17,iOS26.5 / iPad Pro M1,iPadOS26.5": [.japanese: "動作確認環境:iPhone12, iOS26.2 / iPhone17,iOS26.5 / iPad Pro M1,iPadOS26.5", .english: "動作確認環境:iPhone12, iOS26.2 / iPhone17,iOS26.5 / iPad Pro M1,iPadOS26.5"],
        "動作確認環境:v178.037 / PM5のみ": [.japanese: "動作確認環境:v178.037 / PM5のみ", .english: "動作確認環境:v178.037 / PM5のみ"],
        "半ば諦めかけていたところ、本社の方にメールをすることにしました。": [.japanese: "半ば諦めかけていたところ、本社の方にメールをすることにしました。", .english: "半ば諦めかけていたところ、本社の方にメールをすることにしました。"],
        "参加の流れ": [.japanese: "参加の流れ", .english: "参加の流れ"],
        "取得頻度:": [.japanese: "取得頻度:", .english: "取得頻度:"],
        "受信したワークアウトデータをインポートしますか？": [.japanese: "受信したワークアウトデータをインポートしますか？", .english: "受信したワークアウトデータをインポートしますか？"],
        "各機能の解説": [.japanese: "各機能の解説", .english: "各機能の解説"],
        "含まれる機能": [.japanese: "含まれる機能", .english: "含まれる機能"],
        "大": [.japanese: "大", .english: "大"],
        "学校の部活動には十分な台数がなく、高価なので艇の人数分を用意することは難しいのが課題でした。": [.japanese: "学校の部活動には十分な台数がなく、高価なので艇の人数分を用意することは難しいのが課題でした。", .english: "学校の部活動には十分な台数がなく、高価なので艇の人数分を用意することは難しいのが課題でした。"],
        "完了": [.japanese: "完了", .english: "完了"],
        "実際にこのアプリの成長を願い、ローエルゴを貸してくださった": [.japanese: "実際にこのアプリの成長を願い、ローエルゴを貸してくださった", .english: "実際にこのアプリの成長を願い、ローエルゴを貸してくださった"],
        "小": [.japanese: "小", .english: "小"],
        "当初はシンプルなデザインを考えていたのですが、": [.japanese: "当初はシンプルなデザインを考えていたのですが、", .english: "当初はシンプルなデザインを考えていたのですが、"],
        "承認する": [.japanese: "承認する", .english: "承認する"],
        "承認待ちの申請": [.japanese: "承認待ちの申請", .english: "承認待ちの申請"],
        "技術的な挑戦": [.japanese: "技術的な挑戦", .english: "技術的な挑戦"],
        "拒否": [.japanese: "拒否", .english: "拒否"],
        "拒否する": [.japanese: "拒否する", .english: "拒否する"],
        "招待コード": [.japanese: "招待コード", .english: "招待コード"],
        "招待コードで申請": [.japanese: "招待コードで申請", .english: "招待コードで申請"],
        "招待コードをメンバーに共有して\n申請を承認するとここに表示されます": [.japanese: "招待コードをメンバーに共有して\n申請を承認するとここに表示されます", .english: "招待コードをメンバーに共有して\n申請を承認するとここに表示されます"],
        "招待コードをリセットすると、現在共有中の全メンバーが削除され、共有が停止されます。\nこの操作は取り消せません。\n\n※ リセットは1週間に1回のみ可能です。": [.japanese: "招待コードをリセットすると、現在共有中の全メンバーが削除され、共有が停止されます。\nこの操作は取り消せません。\n\n※ リセットは1週間に1回のみ可能です。", .english: "招待コードをリセットすると、現在共有中の全メンバーが削除され、共有が停止されます。\nこの操作は取り消せません。\n\n※ リセットは1週間に1回のみ可能です。"],
        "招待コードを入力": [.japanese: "招待コードを入力", .english: "招待コードを入力"],
        "接続しているPM5の数が多くなる/受信頻度を上げるほど動作に影響が出る可能性があります。": [.japanese: "接続しているPM5の数が多くなる/受信頻度を上げるほど動作に影響が出る可能性があります。", .english: "接続しているPM5の数が多くなる/受信頻度を上げるほど動作に影響が出る可能性があります。"],
        "操作しやすいレイアウトを心がけたりと、": [.japanese: "操作しやすいレイアウトを心がけたりと、", .english: "操作しやすいレイアウトを心がけたりと、"],
        "文字通り最初に設定したワークアウトを繰り返すことができます。押すとワークアウトを保存・破棄を選択し、自動的にPM5のリセット->ワークアウトの設定が完了します。": [.japanese: "文字通り最初に設定したワークアウトを繰り返すことができます。押すとワークアウトを保存・破棄を選択し、自動的にPM5のリセット->ワークアウトの設定が完了します。", .english: "文字通り最初に設定したワークアウトを繰り返すことができます。押すとワークアウトを保存・破棄を選択し、自動的にPM5のリセット->ワークアウトの設定が完了します。"],
        "時間": [.japanese: "時間", .english: "時間"],
        "時間:": [.japanese: "時間:", .english: "時間:"],
        "最大3名のメンバーへのプラン共有に加え、CSV形式での記録出力や高度なレースビュー、グラフィカルなアナリティクスを開放します。プロコーチ・エリートチームのためのプランです。": [.japanese: "最大3名のメンバーへのプラン共有に加え、CSV形式での記録出力や高度なレースビュー、グラフィカルなアナリティクスを開放します。プロコーチ・エリートチームのためのプランです。", .english: "In addition to plan sharing for up to 3 members, CSV export, advanced Race View, and graphical analytics are unlocked. This plan is designed for professional coaches and elite teams."],
        "最大同時接続数は10台までにしていますが、使用者の端末の性能に応じて接続台数を変更してください。": [.japanese: "最大同時接続数は10台までにしていますが、使用者の端末の性能に応じて接続台数を変更してください。", .english: "最大同時接続数は10台までにしていますが、使用者の端末の性能に応じて接続台数を変更してください。"],
        "最大表示人数": [.japanese: "最大表示人数", .english: "最大表示人数"],
        "最後に、": [.japanese: "最後に、", .english: "最後に、"],
        "有効期限": [.japanese: "有効期限", .english: "有効期限"],
        "本アプリはConcept2公式のものではないので更新はできません。": [.japanese: "本アプリはConcept2公式のものではないので更新はできません。", .english: "本アプリはConcept2公式のものではないので更新はできません。"],
        "本当にありがとうございます。": [.japanese: "本当にありがとうございます。", .english: "本当にありがとうございます。"],
        "業界初('26/3/5時点)となるBLEで複数台のライブデータ取得に成功": [.japanese: "業界初('26/3/5時点)となるBLEで複数台のライブデータ取得に成功", .english: "業界初('26/3/5時点)となるBLEで複数台のライブデータ取得に成功"],
        "次に、開発案を出してくれた": [.japanese: "次に、開発案を出してくれた", .english: "次に、開発案を出してくれた"],
        "気象庁の提供する地点全てを取得可能に。": [.japanese: "気象庁の提供する地点全てを取得可能に。", .english: "気象庁の提供する地点全てを取得可能に。"],
        "潮汐データを表示したり、PM5と接続したりできる唯一の統合型アプリとなりました。": [.japanese: "潮汐データを表示したり、PM5と接続したりできる唯一の統合型アプリとなりました。", .english: "潮汐データを表示したり、PM5と接続したりできる唯一の統合型アプリとなりました。"],
        "潮汐データ取得地点を9地点から239地点へ。": [.japanese: "潮汐データ取得地点を9地点から239地点へ。", .english: "潮汐データ取得地点を9地点から239地点へ。"],
        "現在ご利用中のプランです": [.japanese: "現在ご利用中のプランです", .english: "現在ご利用中のプランです"],
        "現在のプラン": [.japanese: "現在のプラン", .english: "現在のプラン"],
        "申請の流れ": [.japanese: "申請の流れ", .english: "申請の流れ"],
        "申請完了": [.japanese: "申請完了", .english: "申請完了"],
        "申請時の表示名": [.japanese: "申請時の表示名", .english: "申請時の表示名"],
        "画面が遷移し、単一距離か単一時間ワークアウトを指定後、それぞれの目標を対応レンジ内で設定し送信します。": [.japanese: "画面が遷移し、単一距離か単一時間ワークアウトを指定後、それぞれの目標を対応レンジ内で設定し送信します。", .english: "画面が遷移し、単一距離か単一時間ワークアウトを指定後、それぞれの目標を対応レンジ内で設定し送信します。"],
        "番号": [.japanese: "番号", .english: "番号"],
        "競技力向上をサポート": [.japanese: "競技力向上をサポート", .english: "競技力向上をサポート"],
        "累積のサマリー": [.japanese: "累積のサマリー", .english: "累積のサマリー"],
        "終了時に保存/破棄を選択し、ワークアウトを終了します。": [.japanese: "終了時に保存/破棄を選択し、ワークアウトを終了します。", .english: "終了時に保存/破棄を選択し、ワークアウトを終了します。"],
        "続けることは簡単ではありません。": [.japanese: "続けることは簡単ではありません。", .english: "続けることは簡単ではありません。"],
        "編集": [.japanese: "編集", .english: "編集"],
        "練習を記録すると顧問の端末に自動配信される": [.japanese: "練習を記録すると顧問の端末に自動配信される", .english: "練習を記録すると顧問の端末に自動配信される"],
        "練習タブの使い方": [.japanese: "練習タブの使い方", .english: "練習タブの使い方"],
        "自分の中に抑えきれない何かがある時、それを思う存分さらけ出してください。（他人に迷惑をかけない範囲で）": [.japanese: "自分の中に抑えきれない何かがある時、それを思う存分さらけ出してください。（他人に迷惑をかけない範囲で）", .english: "自分の中に抑えきれない何かがある時、それを思う存分さらけ出してください。（他人に迷惑をかけない範囲で）"],
        "自動更新": [.japanese: "自動更新", .english: "自動更新"],
        "自動更新は停止されています": [.japanese: "自動更新は停止されています", .english: "自動更新は停止されています"],
        "自動更新をキャンセル": [.japanese: "自動更新をキャンセル", .english: "自動更新をキャンセル"],
        "艇種を選択": [.japanese: "艇種を選択", .english: "艇種を選択"],
        "艇速やストロークテンポを計測できるアプリを開発することを思い立ちました。": [.japanese: "艇速やストロークテンポを計測できるアプリを開発することを思い立ちました。", .english: "艇速やストロークテンポを計測できるアプリを開発することを思い立ちました。"],
        "表示個数 (列数)": [.japanese: "表示個数 (列数)", .english: "表示個数 (列数)"],
        "表示内容のカスタマイズ": [.japanese: "表示内容のカスタマイズ", .english: "表示内容のカスタマイズ"],
        "表示名を入力してください": [.japanese: "表示名を入力してください", .english: "表示名を入力してください"],
        "表示範囲（先頭からの距離）": [.japanese: "表示範囲（先頭からの距離）", .english: "表示範囲（先頭からの距離）"],
        "複数台のPM5にデータの送信ができるように": [.japanese: "複数台のPM5にデータの送信ができるように", .english: "複数台のPM5にデータの送信ができるように"],
        "見やすい配色やアイコンを選んだり、": [.japanese: "見やすい配色やアイコンを選んだり、", .english: "見やすい配色やアイコンを選んだり、"],
        "記録の取得に失敗しました": [.japanese: "記録の取得に失敗しました", .english: "記録の取得に失敗しました"],
        "記録を取得中..": [.japanese: "記録を取得中..", .english: "記録を取得中.."],
        "謝辞": [.japanese: "謝辞", .english: "謝辞"],
        "距離:": [.japanese: "距離:", .english: "距離:"],
        "送信するとともにアプリ内の数値がPM5の画面と合致するので、任意のタイミングでワークアウト開始します。": [.japanese: "送信するとともにアプリ内の数値がPM5の画面と合致するので、任意のタイミングでワークアウト開始します。", .english: "送信するとともにアプリ内の数値がPM5の画面と合致するので、任意のタイミングでワークアウト開始します。"],
        "送信後、ダッシュボード画面に自動で遷移し全ての接続状況やワークアウト状況が見られます。": [.japanese: "送信後、ダッシュボード画面に自動で遷移し全ての接続状況やワークアウト状況が見られます。", .english: "送信後、ダッシュボード画面に自動で遷移し全ての接続状況やワークアウト状況が見られます。"],
        "閉じる": [.japanese: "閉じる", .english: "閉じる"],
        "開発の手伝いをしていただけたのです。": [.japanese: "開発の手伝いをしていただけたのです。", .english: "開発の手伝いをしていただけたのです。"],
        "開発者から": [.japanese: "開発者から", .english: "開発者から"],
        "開発者からのメッセージ": [.japanese: "開発者からのメッセージ", .english: "開発者からのメッセージ"],
        "顧問からチーム招待コードをもらう": [.japanese: "顧問からチーム招待コードをもらう", .english: "顧問からチーム招待コードをもらう"],
        "顧問から共有された8文字のチーム招待コード": [.japanese: "顧問から共有された8文字のチーム招待コード", .english: "顧問から共有された8文字のチーム招待コード"],
        "顧問から共有された招待コードを入力してチームに参加します。": [.japanese: "顧問から共有された招待コードを入力してチームに参加します。", .english: "顧問から共有された招待コードを入力してチームに参加します。"],
        "顧問が承認するとチームに追加される": [.japanese: "顧問が承認するとチームに追加される", .english: "顧問が承認するとチームに追加される"],
        "顧問の先生": [.japanese: "顧問の先生", .english: "顧問の先生"],
        "顧問やチームリーダーから発行された\nチーム招待コードを入力してください": [.japanese: "顧問やチームリーダーから発行された\nチーム招待コードを入力してください", .english: "顧問やチームリーダーから発行された\nチーム招待コードを入力してください"],
        "PM5 複数台同時接続 (最大4台)": [.japanese: "PM5 複数台同時接続 (最大4台)", .english: "Multi-PM5 Connection (Up to 4)"],
        "PM5 複数台同時接続 (最大10台)": [.japanese: "PM5 複数台同時接続 (最大10台)", .english: "Multi-PM5 Connection (Up to 10)"],
        "全国潮位の任意選択・確認": [.japanese: "全国潮位の任意選択・確認", .english: "Select & View Nationwide Tide Stations"],
        "1:複数通信 (複数PM5制御)時": [.japanese: "1:複数通信 (複数PM5制御)時", .english: "Multi-PM5 Control"],
        "複数PM5制御を選択後、PM5をスキャンします。": [.japanese: "複数PM5制御を選択後、PM5をスキャンします。", .english: "Select Multi-PM5 Control, then scan for PM5s."],
        "※これを利用するにはRowPilot Pro以上のサブスクリプション登録が必要です（Proは最大4台、Manager以上は最大10台）。": [.japanese: "※これを利用するにはRowPilot Pro以上のサブスクリプション登録が必要です（Proは最大4台、Manager以上は最大10台）。", .english: "Requires RowPilot Pro or above (Pro: up to 4, Manager+: up to 10)."],
        "ForceCurveの可視化や全国潮位の任意選択、PM5最大4台の同時制御、ゴーストレース機能など、本格的なトレーニングをサポートする上位プランです。": [.japanese: "ForceCurveの可視化や全国潮位の任意選択、PM5最大4台の同時制御、ゴーストレース機能など、本格的なトレーニングをサポートする上位プランです。", .english: "Premium plan for serious athletes, including ForceCurve visualization, arbitrary nationwide tide selection, multi-PM5 control up to 4 devices, and ghost racing."],
        "Proプランの全機能に加え、PM5最大10台の同時接続や記録共有など、指導者向けのモニタリング機能を開放するプランです。": [.japanese: "Proプランの全機能に加え、PM5最大10台の同時接続や記録共有など、指導者向けのモニタリング機能を開放するプランです。", .english: "Includes all Pro features, plus multi-PM5 connection up to 10 devices and workout sharing for coaches."],
        "Heart Rate Sensor": [.japanese: "心拍センサー", .english: "Heart Rate Sensor"],
        "Heart Rate": [.japanese: "心拍数", .english: "Heart Rate"],
        "Avg HR": [.japanese: "平均心拍", .english: "Avg HR"],
        "Max HR": [.japanese: "最大心拍", .english: "Max HR"],
        "Not Connected": [.japanese: "未接続", .english: "Not Connected"],
        "Max 50 Intervals Reached": [.japanese: "最大50インターバルに達しました", .english: "Max 50 Intervals Reached"],
        "接続済み": [.japanese: "接続済み", .english: "Connected"],
        "接続中...": [.japanese: "接続中...", .english: "Connecting..."],
        "未接続": [.japanese: "未接続", .english: "Not Connected"],
        "接続": [.japanese: "接続", .english: "Connect"],
        "スキャン停止": [.japanese: "スキャン停止", .english: "Stop Scan"],
        "心拍センサーをスキャン": [.japanese: "心拍センサーをスキャン", .english: "Scan Heart Rate Sensors"],
        "検出された心拍センサー": [.japanese: "検出された心拍センサー", .english: "Discovered Heart Rate Sensors"],
        "付近のBLE心拍計(0x180D)を検索中...": [.japanese: "付近のBLE心拍計(0x180D)を検索中...", .english: "Searching for nearby BLE HR sensors (0x180D)..."],
        "スキャンを開始してセンサーを選択してください": [.japanese: "スキャンを開始してセンサーを選択してください", .english: "Start scanning and select a heart rate sensor."],
        "切断して記憶を解除": [.japanese: "切断して記憶を解除", .english: "Disconnect & Forget"],
        "BLE心拍センサーをiPhoneへ直接接続できます（PM5へ接続済みのセンサー値も自動読取します）": [.japanese: "BLE心拍センサーをiPhoneへ直接接続できます（PM5へ接続済みのセンサー値も自動読取します）", .english: "Connect a BLE heart rate sensor directly to iPhone (PM5-paired HR data is also read automatically)."],
        "PM5との接続が切断されました": [.japanese: "PM5との接続が切断されました", .english: "PM5 Disconnected"],
        "PM5との接続が切れました。ここまでの記録を保存できます。": [.japanese: "PM5との接続が切れました。ここまでの記録を保存できます。", .english: "Connection to the PM5 was lost. You can still save your recorded workout."],
        "さらに読み込む": [.japanese: "さらに読み込む", .english: "Load More"],
        "SOS Alarm Active": [.japanese: "SOS警報鳴動中", .english: "SOS Alarm Active"],
        "Stop SOS": [.japanese: "SOS停止", .english: "Stop SOS"],
        "Unknown": [.japanese: "不明", .english: "Unknown"],
        "SOS Location": [.japanese: "SOS位置情報", .english: "SOS Location"],
        "Interval": [.japanese: "インターバル", .english: "Interval"],
        "Syncing...": [.japanese: "同期中...", .english: "Syncing..."],
        "Retry": [.japanese: "再試行", .english: "Retry"],
        "View Details": [.japanese: "詳細を見る", .english: "View Details"],
        "Additional Info": [.japanese: "追加情報", .english: "Additional Info"],
        "Saved": [.japanese: "保存済", .english: "Saved"],
        "Avg Power": [.japanese: "平均パワー", .english: "Avg Power"],
        "Max connection limit is %d devices": [.japanese: "最大接続台数は%d台までです", .english: "Max connection limit is %d devices"],
        "進行中のダッシュボードに戻る": [.japanese: "進行中のダッシュボードに戻る", .english: "Return to Active Dashboard"],
        "計測データを保持したまま画面を再開します": [.japanese: "計測データを保持したまま画面を再開します", .english: "Resume without losing workout progress"],
        "個人1:1接続中のPM5があります": [.japanese: "個人1:1接続中のPM5があります", .english: "A PM5 is currently connected in 1:1 mode"],
        "1対1接続中のPM5はBluetoothスキャンに表示されません。複数台モードで使用するには一度解除してください。": [.japanese: "1対1接続中のPM5はBluetoothスキャンに表示されません。複数台モードで使用するには一度解除してください。", .english: "A PM5 connected in 1:1 mode will not appear in scan results. Disconnect it first to use multi-PM5 mode."],
        "1:1接続を解除してスキャン": [.japanese: "1:1接続を解除してスキャン", .english: "Disconnect 1:1 & Scan"],
        "セッション全体を一括CSVエクスポート": [.japanese: "セッション全体を一括CSVエクスポート", .english: "Export Entire Session as CSV"],
        "未保存のデータがあります": [.japanese: "未保存のデータがあります", .english: "Unsaved Workout Data"],
        "破棄してメニューを変更": [.japanese: "破棄してメニューを変更", .english: "Discard & Change Workout"],
        "現在のワークアウト結果はまだ保存されていません。メニューを変更すると現在の計測データがリセットされます。": [.japanese: "現在のワークアウト結果はまだ保存されていません。メニューを変更すると現在の計測データがリセットされます。", .english: "Current workout results are not saved. Changing the workout will reset current metrics."],
        "結果を保存済みです。同じメニューをもう一度開始しますか？": [.japanese: "結果を保存済みです。同じメニューをもう一度開始しますか？", .english: "Results are already saved. Start the same workout again?"],
        "この端末ではSMSを送信できません": [.japanese: "この端末ではSMSを送信できません", .english: "SMS is not available on this device"],
        "位置情報メッセージをコピー": [.japanese: "位置情報メッセージをコピー", .english: "Copy SOS Message"],
        "計測距離が0mの短いセッションです。保存しますか？": [.japanese: "計測距離が0mの短いセッションです。保存しますか？", .english: "This session has 0m distance. Do you still want to save it?"],
    ]

    
    
    /// Get localized string
    func string(_ key: String) -> String {
        return translations[key]?[language] ?? key
    }
    
    func setLanguage(_ displayLanguage: AppLanguage) {
        self.language = displayLanguage
    }
}

extension String {
    var localized: String {
        return LocalizationManager.shared.string(self)
    }
}
