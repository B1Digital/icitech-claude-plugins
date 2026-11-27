# iOS ayarlarını TestFlight'a hazırlar. Tekrar çalıştırmak güvenlidir.
#   run.sh patch_ios.rb <flutter_kökü> [--ipad-all-orientations]
# - Info.plist: ITSAppUsesNonExemptEncryption=false (şifreleme sorusu çıkmaz)
# - Info.plist: UIRequiresFullScreen=true ve UIRequiresFullScreen~ipad=true
#   (iPad multitasking için "tüm yönler" zorunluluğu kalkar, yükleme hatası çıkmaz)
# - Info.plist: UISupportedInterfaceOrientations~ipad
#     iPhone sadece dikeyse -> Portrait + PortraitUpsideDown
#     iPhone yatay da destekliyorsa ya da --ipad-all-orientations -> dört yön
# - project.pbxproj: her PRODUCT_BUNDLE_IDENTIFIER'ın önüne DEVELOPMENT_TEAM (ICI TECH)
require 'json'
require_relative 'config'

root = File.expand_path(ARGV[0] || abort('kullanım: patch_ios.rb <flutter_kökü>'))
force_all = ARGV.include?('--ipad-all-orientations')
plist = File.join(root, 'ios/Runner/Info.plist')
pbx = File.join(root, 'ios/Runner.xcodeproj/project.pbxproj')
abort "Info.plist yok: #{plist}" unless File.exist?(plist)

def pb(plist, cmd)
  system('/usr/libexec/PlistBuddy', '-c', cmd, plist, out: File::NULL, err: File::NULL)
end

def set_bool(plist, key, val)
  pb(plist, "Set :#{key} #{val}") || pb(plist, "Add :#{key} bool #{val}")
end

set_bool(plist, 'ITSAppUsesNonExemptEncryption', false)
set_bool(plist, 'UIRequiresFullScreen', true)
set_bool(plist, 'UIRequiresFullScreen~ipad', true)

iphone = (JSON.parse(`plutil -extract UISupportedInterfaceOrientations json -o - "#{plist}" 2>/dev/null`) rescue [])
landscape = iphone.any? { |o| o.include?('Landscape') }
ipad = if force_all || landscape
         %w[UIInterfaceOrientationPortrait UIInterfaceOrientationPortraitUpsideDown
            UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight]
       else
         %w[UIInterfaceOrientationPortrait UIInterfaceOrientationPortraitUpsideDown]
       end
pb(plist, 'Delete :UISupportedInterfaceOrientations~ipad')
pb(plist, 'Add :UISupportedInterfaceOrientations~ipad array')
ipad.each_with_index { |o, i| pb(plist, "Add :UISupportedInterfaceOrientations~ipad:#{i} string #{o}") }

text = File.read(pbx)
text = text.gsub(/^\s*DEVELOPMENT_TEAM = [^;]*;\n/, '')
text = text.gsub(/^(\s*)(PRODUCT_BUNDLE_IDENTIFIER = )/) { "#{$1}DEVELOPMENT_TEAM = #{IciTF.team_id};\n#{$1}#{$2}" }
File.write(pbx, text)

system('plutil', '-lint', '-s', plist) or abort 'Info.plist bozuldu!'
puts JSON.pretty_generate(
  encryption: 'ITSAppUsesNonExemptEncryption=false',
  full_screen: 'UIRequiresFullScreen + ~ipad = true',
  iphone_orientations: iphone,
  ipad_orientations: ipad,
  development_team_lines: text.scan("DEVELOPMENT_TEAM = #{IciTF.team_id};").size
)
