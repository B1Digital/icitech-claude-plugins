# fastlane/IciTestflight dosyasını yazar ve Fastfile'a import eder.
#   run.sh setup_fastlane.rb <flutter_kökü> <bundle_id> <flavor|"">
# Projenin kendi Fastfile'ı varsa içeriğine dokunulmaz, sadece en üste
# import("IciTestflight") satırı eklenir. Lane adı ici_beta olduğu için mevcut
# lane'lerle çakışmaz. Appfile yoksa ICI TECH için oluşturulur.
require_relative 'config'

root, bid, flavor = ARGV
abort 'kullanım: setup_fastlane.rb <flutter_kökü> <bundle_id> <flavor|"">' unless root && bid
flavor ||= ''
dir = File.join(File.expand_path(root), 'fastlane')
Dir.mkdir(dir) unless Dir.exist?(dir)

tpl = File.read(File.join(__dir__, 'templates/IciTestflight'))
File.write(File.join(dir, 'IciTestflight'),
           tpl.gsub('__BUNDLE_ID__', bid).gsub('__FLAVOR__', flavor).gsub('__TEAM_ID__', IciTF.team_id).gsub('__ASC_KEY_PATH__', IciTF.asc_key_path))

fastfile = File.join(dir, 'Fastfile')
line = 'import("IciTestflight")'
if !File.exist?(fastfile)
  File.write(fastfile, "#{line}\n")
elsif !File.read(fastfile).include?(line)
  File.write(fastfile, "#{line}\n" + File.read(fastfile))
end

appfile = File.join(dir, 'Appfile')
unless File.exist?(appfile)
  File.write(appfile, %(app_identifier("#{bid}")\nteam_id("#{IciTF.team_id}")\n))
end

puts "OK fastlane hazır: #{dir} (lane: fastlane ios ici_beta, flavor=#{flavor.empty? ? 'yok' : flavor})"
