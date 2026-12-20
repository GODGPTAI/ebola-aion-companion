/// Exact opt-in camera grammar. A request is not capture confirmation.
/// These twelve command languages are not an unrestricted AI conversation model.
enum EbolaVoiceAction { photo, startVideo, stopVideo, syncMedia, wake, stopListening }

class EbolaVoiceCommand {
  static const languages = <String, String>{
    'en':'English', 'hi':'हिन्दी', 'bn':'বাংলা', 'ta':'தமிழ்',
    'te':'తెలుగు', 'mr':'मराठी', 'gu':'ગુજરાતી', 'ur':'اردو',
    'es':'Español', 'fr':'Français', 'ar':'العربية', 'de':'Deutsch',
  };

  static String language(String locale) => locale.toLowerCase().split(RegExp('[-_]')).first;
  // Photo / start video / stop video / sync / stop listening.
  static const _phrases = <String,List<List<String>>>{
    'en': [['photo','take photo','take a photo','shoot photo','take picture','take a picture','photo lo'],['start video','shoot video','record video','start recording','video shuru karo'],['stop video','stop recording','video band karo'],['sync media','download media','sync photos'],['stop listening']],
    'hi': [['फोटो लो','फोटो खींचो','फोटो'],['वीडियो चालू करो','वीडियो शुरू करो'],['वीडियो बंद करो','वीडियो बंद'],['मीडिया डाउनलोड करो','फोटो डाउनलोड करो'],['सुनना बंद करो']],
    'bn': [['ছবি তোলো','ছবি তুলো','ফটো তোলো'],['ভিডিও শুরু করো','ভিডিও চালু করো'],['ভিডিও বন্ধ করো'],['মিডিয়া ডাউনলোড করো'],['শোনা বন্ধ করো']],
    'ta': [['படம் எடு','புகைப்படம் எடு'],['வீடியோ தொடங்கு'],['வீடியோ நிறுத்து'],['மீடியா பதிவிறக்கு'],['கேட்பதை நிறுத்து']],
    'te': [['ఫోటో తీయి','ఫోటో తీయండి'],['వీడియో ప్రారంభించు'],['వీడియో ఆపు'],['మీడియా డౌన్‌లోడ్ చేయి'],['వినడం ఆపు']],
    'mr': [['फोटो काढ','फोटो काढा'],['व्हिडिओ सुरू कर','व्हिडिओ सुरू करा'],['व्हिडिओ बंद कर','व्हिडिओ बंद करा'],['मीडिया डाउनलोड कर'],['ऐकणे थांबव']],
    'gu': [['ફોટો લો','ફોટો પાડો'],['વિડિયો શરૂ કરો'],['વિડિયો બંધ કરો'],['મીડિયા ડાઉનલોડ કરો'],['સાંભળવાનું બંધ કરો']],
    'ur': [['تصویر لو','تصویر کھینچو'],['ویڈیو شروع کرو'],['ویڈیو بند کرو'],['میڈیا ڈاؤن لوڈ کرو'],['سننا بند کرو']],
    'es': [['toma una foto','haz una foto'],['inicia el vídeo','inicia el video','graba un video'],['detén el vídeo','deten el video','detén el video'],['descarga los archivos'],['deja de escuchar']],
    'fr': [['prends une photo'],['lance la vidéo','démarre la vidéo'],['arrête la vidéo'],['télécharge les médias'],['arrête d’écouter']],
    'ar': [['التقط صورة','خذ صورة'],['ابدأ الفيديو'],['أوقف الفيديو'],['نزّل الوسائط','تحميل الوسائط'],['توقف عن الاستماع']],
    'de': [['mach ein foto','foto machen'],['starte das video','video starten'],['stoppe das video','video stoppen'],['medien herunterladen'],['hör auf zuzuhören']],
  };
  static const _replies = <String,List<String>>{
    'en':['Photo requested.','Video start requested.','Video stop requested.','Media sync requested.','I am listening.','Voice control off.'],
    'hi':['फोटो लेने का अनुरोध किया गया।','वीडियो शुरू करने का अनुरोध किया गया।','वीडियो रोकने का अनुरोध किया गया।','मीडिया डाउनलोड का अनुरोध किया गया।','मैं सुन रहा हूँ।','आवाज़ नियंत्रण बंद।'],
    'bn':['ছবি তোলার অনুরোধ করা হয়েছে।','ভিডিও শুরু করার অনুরোধ করা হয়েছে।','ভিডিও বন্ধ করার অনুরোধ করা হয়েছে।','মিডিয়া ডাউনলোডের অনুরোধ করা হয়েছে।','আমি শুনছি।','ভয়েস নিয়ন্ত্রণ বন্ধ।'],
    'ta':['புகைப்படம் எடுக்க கோரப்பட்டது.','வீடியோ தொடங்க கோரப்பட்டது.','வீடியோ நிறுத்த கோரப்பட்டது.','மீடியா பதிவிறக்க கோரப்பட்டது.','நான் கேட்கிறேன்.','குரல் கட்டுப்பாடு நிறுத்தப்பட்டது.'],
    'te':['ఫోటో కోసం అభ్యర్థించబడింది.','వీడియో ప్రారంభించమని అభ్యర్థించబడింది.','వీడియో ఆపమని అభ్యర్థించబడింది.','మీడియా డౌన్‌లోడ్ అభ్యర్థించబడింది.','నేను వింటున్నాను.','వాయిస్ నియంత్రణ ఆఫ్.'],
    'mr':['फोटोची विनंती केली.','व्हिडिओ सुरू करण्याची विनंती केली.','व्हिडिओ थांबवण्याची विनंती केली.','मीडिया डाउनलोडची विनंती केली.','मी ऐकत आहे.','आवाज नियंत्रण बंद.'],
    'gu':['ફોટો લેવાની વિનંતી કરી.','વિડિયો શરૂ કરવાની વિનંતી કરી.','વિડિયો બંધ કરવાની વિનંતી કરી.','મીડિયા ડાઉનલોડની વિનંતી કરી.','હું સાંભળી રહ્યો છું.','વૉઇસ નિયંત્રણ બંધ.'],
    'ur':['تصویر لینے کی درخواست کی گئی۔','ویڈیو شروع کرنے کی درخواست کی گئی۔','ویڈیو روکنے کی درخواست کی گئی۔','میڈیا ڈاؤن لوڈ کی درخواست کی گئی۔','میں سن رہا ہوں۔','آواز کا کنٹرول بند۔'],
    'es':['Foto solicitada.','Inicio de vídeo solicitado.','Detención de vídeo solicitada.','Descarga de archivos solicitada.','Te escucho.','Control de voz desactivado.'],
    'fr':['Photo demandée.','Démarrage vidéo demandé.','Arrêt vidéo demandé.','Téléchargement demandé.','Je vous écoute.','Commande vocale désactivée.'],
    'ar':['تم طلب التقاط صورة.','تم طلب بدء الفيديو.','تم طلب إيقاف الفيديو.','تم طلب تنزيل الوسائط.','أنا أستمع.','تم إيقاف التحكم الصوتي.'],
    'de':['Foto angefordert.','Videostart angefordert.','Videostopp angefordert.','Medienübertragung angefordert.','Ich höre zu.','Sprachsteuerung aus.'],
  };
  static const _actions = [EbolaVoiceAction.photo,EbolaVoiceAction.startVideo,EbolaVoiceAction.stopVideo,EbolaVoiceAction.syncMedia,EbolaVoiceAction.stopListening];
  static String? reply(EbolaVoiceAction action, String locale) => _replies[language(locale)]?[action.index];

  // Arbitrary requests require a fresh, anchored wake phrase, not a loose
  // match in background speech. Preserve the original text for AI routing.
  static String? relayText(String input, {bool awake = false}) {
    final match = RegExp(r'^(?:hey ebola|hey e bola|hello ebola|हेलो इबोला|हे इबोला|हेय इबोला|हे एबोला|হেই ইবোলা|হে ইবোলা|ஹே எபோலா|హే ఎబోలా|હે ઇબોલા|ہے ایبولا|ہی ایبولا|هاي إيبولا|هي إيبولا)(?:[ ,.!?;:।،؟！]+|$)', caseSensitive: false).firstMatch(input.trim());
    if (match == null && !awake) return null;
    final text = match == null ? input.trim() : input.trim().substring(match.end).trim();
    return text.isEmpty || text.length > 1800 ? null : text;
  }

  static bool photoQuestion(String text) => RegExp(
    r'^(?:take (?:a )?(?:photo|picture) and |photo lo aur |फोटो (?:लो|खींचो) और |(?:ছবি তোলো|ছবি তুলো) আর )\S',
    caseSensitive: false).hasMatch(text.trim());

  static EbolaVoiceAction? parse(String input, {bool awake = false, String locale = 'en'}) {
    var words = input.toLowerCase().trim().replaceAll(RegExp(r'[,!.?;:।،؟！]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    final prefix = RegExp(r'^(?:hey ebola|hey e bola|hello ebola|हेलो इबोला|हे इबोला|हेय इबोला|हे एबोला|হেই ইবোলা|হে ইবোলা|ஹே எபோலா|హే ఎబోలా|હે ઇબોલા|ہے ایبولا|ہی ایبولا|هاي إيبولا|هي إيبولا)(?: |$)');
    final match = prefix.firstMatch(words);
    if (match != null) {
      words = words.substring(match.end).trim();
      if (words.isEmpty) return EbolaVoiceAction.wake;
    } else if (!awake) {
      return null;
    }
    final phrases = _phrases[language(locale)];
    if (phrases == null) return null;
    for (var i = 0; i < phrases.length; i++) {
      if (phrases[i].contains(words)) return _actions[i];
    }
    return null;
  }
}
