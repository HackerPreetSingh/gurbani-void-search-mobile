/// Not on the web: the app has the voice index in its own database.
Future<String> fetchVoiceIndexText(String url) =>
    Future.error(UnsupportedError('The web voice index is only used on the website'));
