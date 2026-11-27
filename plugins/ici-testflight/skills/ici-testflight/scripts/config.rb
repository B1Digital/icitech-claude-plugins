# App Store Connect ayarları. Bütün betikler bunu yükler.
#
# Kişisel bilgiler (Apple ID, testçiler) REPODA DEĞİL, makinedeki yerel dosyada:
#   ~/.fastlane/ici_testflight.json   (yol: ICI_TF_CONFIG ile değiştirilebilir)
#   {
#     "apple_id": "ornek@firma.com",               // sadece fastlane produce için
#     "asc_key_path": "~/.fastlane/xxx/api_key.json",
#     "team_id": "XXXXXXXXXX",
#     "itc_team_id": "123456789",
#     "internal_testers": ["Ad Soyad", "Ad Soyad"], // ASC kullanıcı adı-soyadı
#     "reference_app": "com.firma.mevcutapp"        // beta review iletişimi buradan kopyalanır
#   }
# API anahtarının kendisi (.p8 / api_key.json) asla repoya konmaz.
require 'json'

module IciTF
  CONFIG_PATH = File.expand_path(ENV['ICI_TF_CONFIG'] || '~/.fastlane/ici_testflight.json')

  def self.local
    @local ||= begin
      JSON.parse(File.read(CONFIG_PATH))
    rescue Errno::ENOENT
      abort "Yerel ayar dosyası yok: #{CONFIG_PATH} (biçim için scripts/config.rb başına bak)"
    end
  end

  def self.setting(key, env)
    ENV[env] || local[key] || abort("#{CONFIG_PATH} içinde '#{key}' eksik")
  end

  def self.asc_key_path = File.expand_path(setting('asc_key_path', 'ICI_ASC_KEY_PATH'))
  def self.team_id      = setting('team_id', 'ICI_TEAM_ID')
  def self.apple_id     = setting('apple_id', 'ICI_APPLE_ID')
  def self.reference_app = setting('reference_app', 'ICI_REFERENCE_APP')
  def self.internal_testers = Array(local['internal_testers'])
  def self.projects_dir = ENV['ICI_PROJECTS_DIR'] || local['projects_dir'] || '/Volumes/MacMini/projects'

  INTERNAL_GROUP = 'test'
  PUBLIC_GROUP   = 'Public Beta'
  DEFAULT_WHATS_NEW = 'Play through the early levels and send feedback on difficulty, bugs or crashes.'

  def self.connect!
    require 'spaceship'
    Spaceship::ConnectAPI.token = Spaceship::ConnectAPI::Token.from(filepath: asc_key_path)
  end

  def self.client
    Spaceship::ConnectAPI.test_flight_request_client
  end

  def self.norm(name)
    name.to_s.unicode_normalize(:nfkd).gsub(/\p{Mn}/, '').downcase.gsub('ı', 'i').squeeze(' ').strip
  end
end
