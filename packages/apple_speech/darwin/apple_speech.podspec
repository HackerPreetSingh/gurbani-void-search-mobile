Pod::Spec.new do |s|
  s.name             = 'apple_speech'
  s.version          = '0.1.0'
  s.summary          = 'On-device Punjabi speech recognition (Apple SpeechTranscriber).'
  s.homepage         = 'https://github.com/HackerPreetSingh/gurbani-void-search-mobile'
  s.license          = { :type => 'Proprietary' }
  s.author           = { 'Gurbani Sagar' => 'none' }
  s.source           = { :path => '.' }
  s.source_files     = 'apple_speech/Sources/apple_speech/**/*.swift'
  s.ios.dependency 'Flutter'
  s.osx.dependency 'FlutterMacOS'
  s.ios.deployment_target = '13.0'
  s.osx.deployment_target = '10.15'
  s.swift_version = '5.9'
end
