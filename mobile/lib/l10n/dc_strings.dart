// dc_strings.dart

class DCStrings {
  final String lang;

  DCStrings(this.lang);

  // fallback to English
  Map<String, String> get _m => _strings[lang] ?? _strings["en"]!;

  // ---------- App / Screen ----------
  String get dailyChallengeTitle => _m["dailyChallengeTitle"]!;
  String get refresh => _m["refresh"]!;
  String get noChallengeData => _m["noChallengeData"]!;
  String get todayOnlyHint => _m["todayOnlyHint"]!;

  // ---------- Hero card ----------
  String get todaysChallenge => _m["todaysChallenge"]!;
  String get completeBeforeExpires => _m["completeBeforeExpires"]!;
  String get completedTitle => _m["completedTitle"]!;
  String get comeBackTomorrow => _m["comeBackTomorrow"]!;
  String get missedTitle => _m["missedTitle"]!;
  String get tryAgainTomorrow => _m["tryAgainTomorrow"]!;
  String get noChallengeYet => _m["noChallengeYet"]!;
  String get startChattingToGenerate => _m["startChattingToGenerate"]!;

  // ---------- Status ----------
  String get statusActive => _m["statusActive"]!;
  String get statusCompleted => _m["statusCompleted"]!;
  String get statusMissed => _m["statusMissed"]!;
  String get statusEmpty => _m["statusEmpty"]!;

  // ---------- Small labels ----------
  String get timeLeft => _m["timeLeft"]!;
  String get progress => _m["progress"]!;

  // ---------- Buttons ----------
  String get start => _m["start"]!;
  String get continueBtn => _m["continueBtn"]!;
  String get done => _m["done"]!;
  String get missed => _m["missed"]!;
  String get locked => _m["locked"]!;

  // ---------- Player ----------
  String get playerTitle => _m["playerTitle"]!;
  String get exit => _m["exit"]!;
  String get check => _m["check"]!;
  String get tryAgain => _m["tryAgain"]!;
  String get next => _m["next"]!;
  String get finish => _m["finish"]!;
  String get attempts => _m["attempts"]!;
  String get typeOneWord => _m["typeOneWord"]!;
  String get yourAnswer => _m["yourAnswer"]!;
  String get correctTxt => _m["correctTxt"]!;
  String get incorrectTxt => _m["incorrectTxt"]!;
  String get correctAnswerLabel => _m["correctAnswerLabel"]!;
  String get submitFailed => _m["submitFailed"]!;

  // ---------- Result (existing) ----------
  String get resultsTitle => _m["resultsTitle"]!;
  String get backToHome => _m["backToHome"]!;
  String get yourScore => _m["yourScore"]!;
  String get pointsGained => _m["pointsGained"]!;
  String get streakLabel => _m["streakLabel"]!;
  String get totalPointsLabel => _m["totalPointsLabel"]!;

  // ---------- Result (NEW) ----------
  String get resultNoQuestionsTitle => _m["resultNoQuestionsTitle"]!;
  String get resultNoQuestionsSubtitle => _m["resultNoQuestionsSubtitle"]!;
  String get resultExcellentTitle => _m["resultExcellentTitle"]!;
  String get resultExcellentSubtitle => _m["resultExcellentSubtitle"]!;
  String get resultGoodJobTitle => _m["resultGoodJobTitle"]!;
  String get resultGoodJobSubtitle => _m["resultGoodJobSubtitle"]!;
  String get resultKeepGoingTitle => _m["resultKeepGoingTitle"]!;
  String get resultKeepGoingSubtitle => _m["resultKeepGoingSubtitle"]!;
  String get resultNoQuestionsBody => _m["resultNoQuestionsBody"]!;
  String get resultHasQuestionsBody => _m["resultHasQuestionsBody"]!;
  String get yourScoreLabel => _m["yourScoreLabel"]!;
  String get correctSuffix => _m["correctSuffix"]!;

  // ==========================================================
  // Translations
  // ==========================================================
  static const Map<String, Map<String, String>> _strings = {
    "en": {
      "dailyChallengeTitle": "Daily Challenge",
      "refresh": "Refresh",
      "noChallengeData": "No challenge data",
      "todayOnlyHint": "Currently, challenges are available for today only.",

      "todaysChallenge": "Today's challenge",
      "completeBeforeExpires": "Complete it before it expires.",

      "completedTitle": "Completed 🎉",
      "comeBackTomorrow": "Come back tomorrow for a new one.",

      "missedTitle": "Missed",
      "tryAgainTomorrow": "You can try again tomorrow.",

      "noChallengeYet": "No challenge yet",
      "startChattingToGenerate": "Start chatting to generate daily challenges.",

      "statusActive": "ACTIVE",
      "statusCompleted": "COMPLETED",
      "statusMissed": "MISSED",
      "statusEmpty": "EMPTY",

      "timeLeft": "Time left",
      "progress": "Progress",

      "start": "Start",
      "continueBtn": "Continue",
      "done": "Done",
      "missed": "Missed",
      "locked": "Locked",

      // Player
      "playerTitle": "Daily Challenge",
      "exit": "Exit",
      "check": "Check",
      "tryAgain": "Try again",
      "next": "Next",
      "finish": "Finish",
      "attempts": "Attempts",
      "typeOneWord": "Type one word:",
      "yourAnswer": "Your answer",
      "correctTxt": "Correct ✅",
      "incorrectTxt": "Incorrect ❌",
      "correctAnswerLabel": "Correct answer:",
      "submitFailed": "Submit failed:",

      // Result (existing)
      "resultsTitle": "Results",
      "backToHome": "Back to Home",
      "yourScore": "Your Score",
      "pointsGained": "Points gained",
      "streakLabel": "Streak",
      "totalPointsLabel": "Total points",

      // Result (NEW)
      "resultNoQuestionsTitle": "No questions today",
      "resultNoQuestionsSubtitle": "Try chatting more to unlock challenges.",
      "resultExcellentTitle": "Excellent! 🎉",
      "resultExcellentSubtitle": "You’re improving fast. Keep the streak!",
      "resultGoodJobTitle": "Good job ✅",
      "resultGoodJobSubtitle": "Nice progress. Tomorrow you’ll do even better.",
      "resultKeepGoingTitle": "Keep going 💪",
      "resultKeepGoingSubtitle": "Mistakes are part of learning. Try again tomorrow!",
      "resultNoQuestionsBody": "No questions were available today.",
      "resultHasQuestionsBody": "Great—tomorrow you’ll get a new set based on your mistakes.",
      "yourScoreLabel": "Your Score",
      "correctSuffix": "correct",
    },

    "ar": {
      "dailyChallengeTitle": "التحدي اليومي",
      "refresh": "تحديث",
      "noChallengeData": "لا يوجد بيانات للتحدي",
      "todayOnlyHint": "حاليًا، التحديات متاحة لليوم فقط.",

      "todaysChallenge": "تحدي اليوم",
      "completeBeforeExpires": "أكمله قبل انتهاء الوقت.",

      "completedTitle": "تم الإنجاز 🎉",
      "comeBackTomorrow": "ارجع غدًا لتحدي جديد.",

      "missedTitle": "فاتك التحدي",
      "tryAgainTomorrow": "يمكنك المحاولة غدًا.",

      "noChallengeYet": "لا يوجد تحدي بعد",
      "startChattingToGenerate": "ابدأ بالدردشة لتوليد تحديات يومية.",

      "statusActive": "نشط",
      "statusCompleted": "مكتمل",
      "statusMissed": "فائت",
      "statusEmpty": "فارغ",

      "timeLeft": "الوقت المتبقي",
      "progress": "التقدم",

      "start": "ابدأ",
      "continueBtn": "متابعة",
      "done": "تم",
      "missed": "فائت",
      "locked": "مقفل",

      // Player
      "playerTitle": "التحدي اليومي",
      "exit": "خروج",
      "check": "تحقق",
      "tryAgain": "حاول مجددًا",
      "next": "التالي",
      "finish": "إنهاء",
      "attempts": "المحاولات",
      "typeOneWord": "اكتب كلمة واحدة:",
      "yourAnswer": "إجابتك",
      "correctTxt": "صحيح ✅",
      "incorrectTxt": "خطأ ❌",
      "correctAnswerLabel": "الإجابة الصحيحة:",
      "submitFailed": "فشل الإرسال:",

      // Result (existing)
      "resultsTitle": "النتائج",
      "backToHome": "العودة للرئيسية",
      "yourScore": "نتيجتك",
      "pointsGained": "النقاط المكتسبة",
      "streakLabel": "السلسلة",
      "totalPointsLabel": "مجموع النقاط",

      // Result (NEW)
      "resultNoQuestionsTitle": "لا يوجد أسئلة اليوم",
      "resultNoQuestionsSubtitle": "جرّب الدردشة أكثر لفتح التحديات.",
      "resultExcellentTitle": "ممتاز! 🎉",
      "resultExcellentSubtitle": "تقدّم رائع. حافظ على السلسلة!",
      "resultGoodJobTitle": "شغل ممتاز ✅",
      "resultGoodJobSubtitle": "تقدّم جميل. غدًا سيكون أفضل.",
      "resultKeepGoingTitle": "كمل 💪",
      "resultKeepGoingSubtitle": "الأخطاء جزء من التعلّم. جرّب غدًا!",
      "resultNoQuestionsBody": "لم تتوفر أسئلة اليوم.",
      "resultHasQuestionsBody": "رائع—غدًا ستحصل على أسئلة جديدة بناءً على أخطائك.",
      "yourScoreLabel": "نتيجتك",
      "correctSuffix": "صحيحة",
    },


    // ✅ باقي اللغات (fr/es/de/tr) خليتهم “نفس نصوصك” + أضفت الجديد بسطرين لكل لغة
    "fr": {
      "dailyChallengeTitle": "Défi quotidien",
      "refresh": "Actualiser",
      "noChallengeData": "Aucune donnée de défi",
      "todayOnlyHint": "Pour l’instant, les défis sont disponibles uniquement pour aujourd’hui.",
      "todaysChallenge": "Défi du jour",
      "completeBeforeExpires": "Terminez-le avant expiration.",
      "completedTitle": "Terminé 🎉",
      "comeBackTomorrow": "Revenez demain pour un nouveau défi.",
      "missedTitle": "Manqué",
      "tryAgainTomorrow": "Vous pouvez réessayer demain.",
      "noChallengeYet": "Pas encore de défi",
      "startChattingToGenerate": "Discutez pour générer des défis quotidiens.",
      "statusActive": "ACTIF",
      "statusCompleted": "TERMINÉ",
      "statusMissed": "MANQUÉ",
      "statusEmpty": "VIDE",
      "timeLeft": "Temps restant",
      "progress": "Progression",
      "start": "Commencer",
      "continueBtn": "Continuer",
      "done": "Fait",
      "missed": "Manqué",
      "locked": "Verrouillé",
      "playerTitle": "Défi quotidien",
      "exit": "Quitter",
      "check": "Vérifier",
      "tryAgain": "Réessayer",
      "next": "Suivant",
      "finish": "Terminer",
      "attempts": "Tentatives",
      "typeOneWord": "Écrivez un mot:",
      "yourAnswer": "Votre réponse",
      "correctTxt": "Correct ✅",
      "incorrectTxt": "Incorrect ❌",
      "correctAnswerLabel": "Bonne réponse:",
      "submitFailed": "Échec de l’envoi:",
      "resultsTitle": "Résultats",
      "backToHome": "Retour à l’accueil",
      "yourScore": "Votre score",
      "pointsGained": "Points gagnés",
      "streakLabel": "Série",
      "totalPointsLabel": "Total des points",

      "resultNoQuestionsTitle": "Aucune question aujourd’hui",
      "resultNoQuestionsSubtitle": "Discutez davantage pour débloquer des défis.",
      "resultExcellentTitle": "Excellent 🎉",
      "resultExcellentSubtitle": "Belle progression. Gardez la série !",
      "resultGoodJobTitle": "Bien joué ✅",
      "resultGoodJobSubtitle": "Bon progrès. Demain sera encore mieux.",
      "resultKeepGoingTitle": "Continuez 💪",
      "resultKeepGoingSubtitle": "Les erreurs font partie de l’apprentissage.",
      "resultNoQuestionsBody": "Aucune question n’était disponible aujourd’hui.",
      "resultHasQuestionsBody": "Demain, vous aurez un nouveau défi basé sur vos erreurs.",
      "yourScoreLabel": "Votre score",
      "correctSuffix": "correct",
    },

    "es": {
      "dailyChallengeTitle": "Desafío diario",
      "refresh": "Actualizar",
      "noChallengeData": "No hay datos del desafío",
      "todayOnlyHint": "Actualmente, los desafíos están disponibles solo para hoy.",
      "todaysChallenge": "Desafío de hoy",
      "completeBeforeExpires": "Complétalo antes de que expire.",
      "completedTitle": "Completado 🎉",
      "comeBackTomorrow": "Vuelve mañana para uno nuevo.",
      "missedTitle": "Perdido",
      "tryAgainTomorrow": "Puedes intentarlo mañana.",
      "noChallengeYet": "Aún no hay desafío",
      "startChattingToGenerate": "Empieza a chatear para generar desafíos diarios.",
      "statusActive": "ACTIVO",
      "statusCompleted": "COMPLETADO",
      "statusMissed": "PERDIDO",
      "statusEmpty": "VACÍO",
      "timeLeft": "Tiempo restante",
      "progress": "Progreso",
      "start": "Empezar",
      "continueBtn": "Continuar",
      "done": "Hecho",
      "missed": "Perdido",
      "locked": "Bloqueado",
      "playerTitle": "Desafío diario",
      "exit": "Salir",
      "check": "Verificar",
      "tryAgain": "Intentar de nuevo",
      "next": "Siguiente",
      "finish": "Finalizar",
      "attempts": "Intentos",
      "typeOneWord": "Escribe una palabra:",
      "yourAnswer": "Tu respuesta",
      "correctTxt": "Correcto ✅",
      "incorrectTxt": "Incorrecto ❌",
      "correctAnswerLabel": "Respuesta correcta:",
      "submitFailed": "Error al enviar:",
      "resultsTitle": "Resultados",
      "backToHome": "Volver al inicio",
      "yourScore": "Tu puntuación",
      "pointsGained": "Puntos ganados",
      "streakLabel": "Racha",
      "totalPointsLabel": "Puntos totales",

      "resultNoQuestionsTitle": "No hay preguntas hoy",
      "resultNoQuestionsSubtitle": "Chatea más para desbloquear desafíos.",
      "resultExcellentTitle": "¡Excelente! 🎉",
      "resultExcellentSubtitle": "Vas muy bien. ¡Mantén la racha!",
      "resultGoodJobTitle": "Buen trabajo ✅",
      "resultGoodJobSubtitle": "Buen progreso. Mañana será mejor.",
      "resultKeepGoingTitle": "Sigue así 💪",
      "resultKeepGoingSubtitle": "Los errores son parte del aprendizaje.",
      "resultNoQuestionsBody": "No hubo preguntas disponibles hoy.",
      "resultHasQuestionsBody": "Mañana tendrás un nuevo desafío basado en tus errores.",
      "yourScoreLabel": "Tu puntuación",
      "correctSuffix": "correctas",
    },

    "de": {
      "dailyChallengeTitle": "Tägliche Herausforderung",
      "refresh": "Aktualisieren",
      "noChallengeData": "Keine Challenge-Daten",
      "todayOnlyHint": "Derzeit sind Challenges nur für heute verfügbar.",
      "todaysChallenge": "Heutige Challenge",
      "completeBeforeExpires": "Schließe sie ab, bevor sie abläuft.",
      "completedTitle": "Abgeschlossen 🎉",
      "comeBackTomorrow": "Komm morgen für eine neue zurück.",
      "missedTitle": "Verpasst",
      "tryAgainTomorrow": "Du kannst es morgen erneut versuchen.",
      "noChallengeYet": "Noch keine Challenge",
      "startChattingToGenerate": "Beginne zu chatten, um tägliche Challenges zu erstellen.",
      "statusActive": "AKTIV",
      "statusCompleted": "ABGESCHLOSSEN",
      "statusMissed": "VERPASST",
      "statusEmpty": "LEER",
      "timeLeft": "Verbleibende Zeit",
      "progress": "Fortschritt",
      "start": "Start",
      "continueBtn": "Weiter",
      "done": "Fertig",
      "missed": "Verpasst",
      "locked": "Gesperrt",
      "playerTitle": "Tägliche Herausforderung",
      "exit": "Beenden",
      "check": "Prüfen",
      "tryAgain": "Nochmal",
      "next": "Weiter",
      "finish": "Fertig",
      "attempts": "Versuche",
      "typeOneWord": "Ein Wort eingeben:",
      "yourAnswer": "Deine Antwort",
      "correctTxt": "Richtig ✅",
      "incorrectTxt": "Falsch ❌",
      "correctAnswerLabel": "Richtige Antwort:",
      "submitFailed": "Senden fehlgeschlagen:",
      "resultsTitle": "Ergebnisse",
      "backToHome": "Zurück zur Startseite",
      "yourScore": "Dein Ergebnis",
      "pointsGained": "Gewonnene Punkte",
      "streakLabel": "Serie",
      "totalPointsLabel": "Gesamtpunkte",

      "resultNoQuestionsTitle": "Heute keine Fragen",
      "resultNoQuestionsSubtitle": "Chatte mehr, um Challenges freizuschalten.",
      "resultExcellentTitle": "Ausgezeichnet! 🎉",
      "resultExcellentSubtitle": "Starke Verbesserung. Serie halten!",
      "resultGoodJobTitle": "Gute Arbeit ✅",
      "resultGoodJobSubtitle": "Guter Fortschritt. Morgen wird’s besser.",
      "resultKeepGoingTitle": "Weiter so 💪",
      "resultKeepGoingSubtitle": "Fehler gehören zum Lernen dazu.",
      "resultNoQuestionsBody": "Heute waren keine Fragen verfügbar.",
      "resultHasQuestionsBody": "Morgen bekommst du neue Fragen basierend auf deinen Fehlern.",
      "yourScoreLabel": "Dein Ergebnis",
      "correctSuffix": "richtig",
    },

    "tr": {
      "dailyChallengeTitle": "Günlük Meydan Okuma",
      "refresh": "Yenile",
      "noChallengeData": "Meydan okuma verisi yok",
      "todayOnlyHint": "Şu anda meydan okumalar yalnızca bugün için mevcut.",
      "todaysChallenge": "Bugünün meydan okuması",
      "completeBeforeExpires": "Süresi dolmadan tamamlayın.",
      "completedTitle": "Tamamlandı 🎉",
      "comeBackTomorrow": "Yarın yeni bir tane için geri gel.",
      "missedTitle": "Kaçırıldı",
      "tryAgainTomorrow": "Yarın tekrar deneyebilirsin.",
      "noChallengeYet": "Henüz meydan okuma yok",
      "startChattingToGenerate": "Günlük meydan okumaları oluşturmak için sohbet etmeye başlayın.",
      "statusActive": "AKTİF",
      "statusCompleted": "TAMAMLANDI",
      "statusMissed": "KAÇIRILDI",
      "statusEmpty": "BOŞ",
      "timeLeft": "Kalan süre",
      "progress": "İlerleme",
      "start": "Başla",
      "continueBtn": "Devam",
      "done": "Bitti",
      "missed": "Kaçırıldı",
      "locked": "Kilitli",
      "playerTitle": "Günlük Meydan Okuma",
      "exit": "Çıkış",
      "check": "Kontrol et",
      "tryAgain": "Tekrar dene",
      "next": "Sonraki",
      "finish": "Bitir",
      "attempts": "Denemeler",
      "typeOneWord": "Bir kelime yaz:",
      "yourAnswer": "Cevabın",
      "correctTxt": "Doğru ✅",
      "incorrectTxt": "Yanlış ❌",
      "correctAnswerLabel": "Doğru cevap:",
      "submitFailed": "Gönderilemedi:",
      "resultsTitle": "Sonuçlar",
      "backToHome": "Ana sayfaya dön",
      "yourScore": "Puanın",
      "pointsGained": "Kazanılan puan",
      "streakLabel": "Seri",
      "totalPointsLabel": "Toplam puan",

      "resultNoQuestionsTitle": "Bugün soru yok",
      "resultNoQuestionsSubtitle": "Meydan okumaları açmak için daha çok sohbet et.",
      "resultExcellentTitle": "Harika! 🎉",
      "resultExcellentSubtitle": "Hızlı gelişiyorsun. Seriyi koru!",
      "resultGoodJobTitle": "İyi iş ✅",
      "resultGoodJobSubtitle": "Güzel ilerleme. Yarın daha iyi olacak.",
      "resultKeepGoingTitle": "Devam et 💪",
      "resultKeepGoingSubtitle": "Hatalar öğrenmenin bir parçasıdır.",
      "resultNoQuestionsBody": "Bugün soru mevcut değildi.",
      "resultHasQuestionsBody": "Yarın hatalarına göre yeni bir meydan okuma alacaksın.",
      "yourScoreLabel": "Puanın",
      "correctSuffix": "doğru",
    },
  };
}
