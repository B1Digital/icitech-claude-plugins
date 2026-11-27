# Bir teslim klasörünü (ya da projects içindeki projeyi) inceler, JSON basar.
#   run.sh inspect.rb <klasör>
# Çıktı: flutter kökü, pubspec adı/sürümü, flavor, prod bundle id, Android id,
# iPhone yönleri, notlar dosyaları ve projects içinde aynı bundle id'li proje.
require 'json'
require 'find'
require_relative 'config'

src = File.expand_path(ARGV[0] || abort('kullanım: inspect.rb <klasör>'))
abort "yok: #{src}" unless File.directory?(src)

SKIP = %w[build .dart_tool .symlinks Pods node_modules .git ephemeral].freeze

def flutter_roots(base, max_depth: 4)
  roots = []
  Find.find(base) do |p|
    rel_depth = p.sub(base, '').count('/')
    if File.directory?(p)
      Find.prune if SKIP.include?(File.basename(p)) || rel_depth > max_depth
      roots << p if File.file?(File.join(p, 'pubspec.yaml')) && File.directory?(File.join(p, 'ios'))
    end
  end
  roots
end

def bundle_ids(pbx)
  File.read(pbx).scan(/PRODUCT_BUNDLE_IDENTIFIER = "?([^";]+)"?;/).flatten.uniq
end

def prod_bundle_id(ids)
  main = ids.reject { |i| i =~ /RunnerTests|\.dev$|\.stg$|\.staging$|\.development$|\$\(/ }
  main.min_by(&:length) || ids.min_by(&:length)
end

root = flutter_roots(src).min_by(&:length) or abort "Flutter projesi bulunamadı: #{src}"
pubspec = File.read(File.join(root, 'pubspec.yaml'))
pbx = File.join(root, 'ios/Runner.xcodeproj/project.pbxproj')
ids = bundle_ids(pbx)
bid = prod_bundle_id(ids)

schemes = Dir[File.join(root, 'ios/Runner.xcodeproj/xcshareddata/xcschemes/*.xcscheme')].map { |f| File.basename(f, '.xcscheme') }
pbx_text = File.read(pbx)
flavor = if schemes.include?('production') && pbx_text.include?('Release-production') &&
            File.exist?(File.join(root, 'lib/main_production.dart'))
           'production'
         else
           ''
         end

plist = File.join(root, 'ios/Runner/Info.plist')
orient = `plutil -extract UISupportedInterfaceOrientations json -o - "#{plist}" 2>/dev/null`
iphone_orients = (JSON.parse(orient) rescue [])

gradle = Dir[File.join(root, 'android/app/build.gradle{,.kts}')].first
android_id = gradle && File.read(gradle)[/applicationId\s*=?\s*"([^"]+)"/, 1]

notes = Dir[File.join(src, '*.md')] + Dir[File.join(root, '*.md')] +
        Dir[File.join(root, '{docs,store}/README.md')]
iphone_only = File.read(pbx).scan(/TARGETED_DEVICE_FAMILY = "?([^";]+)"?;/).flatten.uniq == ['1']

# projects içinde aynı prod bundle id'li proje (bu klasörün kendisi hariç)
existing = []
Dir.glob(File.join(IciTF.projects_dir, '{*,*/*,*/*/*}/ios/Runner.xcodeproj/project.pbxproj')).each do |p|
  proj_root = File.expand_path('../../..', p)
  next if proj_root == root || proj_root.start_with?(src)
  existing << proj_root if bundle_ids(p).include?(bid)
end

puts JSON.pretty_generate(
  source: src,
  flutter_root: root,
  root_relative_to_source: root.sub(src, '').sub(%r{^/}, ''),
  pubspec_name: pubspec[/^name:\s*(\S+)/, 1],
  version: pubspec[/^version:\s*(\S+)/, 1],
  flavor: flavor,
  schemes: schemes,
  bundle_id: bid,
  all_bundle_ids: ids,
  android_id: android_id,
  iphone_orientations: iphone_orients,
  iphone_only: iphone_only,
  development_team_set: pbx_text.include?("DEVELOPMENT_TEAM = #{IciTF.team_id};"),
  has_fastlane: File.exist?(File.join(root, 'fastlane/Fastfile')),
  notes: notes.uniq,
  existing_in_projects: existing
)
