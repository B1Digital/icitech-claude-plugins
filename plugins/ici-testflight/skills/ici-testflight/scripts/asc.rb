# App Store Connect işlemleri (ICI TECH API anahtarıyla).
#   run.sh asc.rb status   <bundle_id>
#   run.sh asc.rb bundle   <bundle_id> "<Ad>"         # Developer Portal'da bundle id yoksa açar
#   run.sh asc.rb wait     <bundle_id> <build_no> [dakika=30]
#   run.sh asc.rb internal <bundle_id>                 # "test" grubu + config'teki testçiler
#   run.sh asc.rb public   <bundle_id> "<beta açıklaması>" ["<what to test>"]
require 'json'
require_relative 'config'
IciTF.connect!
C = IciTF.client

cmd, bid, *rest = ARGV
abort File.read(__FILE__).lines[1..6].join unless cmd && bid

def app_for(bid)
  Spaceship::ConnectAPI::App.find(bid)
end

def builds(app, limit = 10)
  Spaceship::ConnectAPI::Build.all(app_id: app.id, sort: '-uploadedDate', limit: limit)
end

def step(label)
  yield
  puts "  #{label}: ok"
rescue StandardError => e
  puts "  #{label}: HATA #{e.message[0, 240]}"
end

case cmd
when 'status'
  app = app_for(bid)
  bundle = Spaceship::ConnectAPI::BundleId.find(bid)
  out = { bundle_id_registered: !bundle.nil?, app_exists: !app.nil? }
  if app
    out[:name] = app.name
    out[:app_id] = app.id
    out[:builds] = builds(app, 5).map { |b| "#{b.app_version}(#{b.version}) #{b.processing_state}" }
    out[:groups] = app.get_beta_groups.map do |g|
      { name: g.name, internal: g.is_internal_group, public_link: g.public_link }
    end
  end
  puts JSON.pretty_generate(out)

when 'bundle'
  name = rest[0] or abort 'Ad gerekli'
  if Spaceship::ConnectAPI::BundleId.find(bid)
    puts "#{bid}: zaten kayıtlı"
  else
    Spaceship::ConnectAPI::BundleId.create(name: name.gsub(/[^A-Za-z0-9 ]/, ' ').squeeze(' ').strip,
                                           platform: 'IOS', identifier: bid)
    puts "#{bid}: Developer Portal'da açıldı"
  end

when 'wait'
  number = rest[0] or abort 'build_no gerekli'
  deadline = Time.now + (rest[1] || 30).to_i * 60
  app = app_for(bid) or abort 'app yok'
  loop do
    b = builds(app, 10).find { |x| x.version == number.to_s }
    state = b&.processing_state || 'GÖRÜNMÜYOR'
    puts "#{Time.now.strftime('%H:%M:%S')} build #{number}: #{state}"
    break if %w[VALID FAILED INVALID].include?(state)
    abort 'zaman aşımı' if Time.now > deadline
    sleep 30
  end

when 'internal'
  app = app_for(bid) or abort 'app yok'
  group = app.get_beta_groups.find { |g| g.is_internal_group && g.name == IciTF::INTERNAL_GROUP }
  unless group
    # app.create_beta_group public-link alanları gönderdiği için internal grupta hata verir.
    C.post('v1/betaGroups', { data: { type: 'betaGroups',
                                      attributes: { name: IciTF::INTERNAL_GROUP, isInternalGroup: true, hasAccessToAllBuilds: true },
                                      relationships: { app: { data: { type: 'apps', id: app.id } } } } })
    group = app.get_beta_groups.find { |g| g.is_internal_group && g.name == IciTF::INTERNAL_GROUP }
    puts "grup '#{group.name}' açıldı"
  end
  members = Spaceship::ConnectAPI::BetaTester.all(filter: { betaGroups: group.id }).map { |t| t.email.to_s.downcase }
  wanted = IciTF.internal_testers.map { |n| IciTF.norm(n) }
  users = Spaceship::ConnectAPI::User.all.select { |u| wanted.include?(IciTF.norm("#{u.first_name} #{u.last_name}")) }
  users.each do |u|
    label = "#{u.first_name} #{u.last_name}"
    if members.include?(u.username.downcase)
      puts "  #{label}: zaten grupta"
      next
    end
    step(label) do
      Spaceship::ConnectAPI.post_beta_tester_assignment(
        beta_group_ids: [group.id],
        attributes: { email: u.username, firstName: u.first_name, lastName: u.last_name }
      )
    end
  end
  found = users.map { |u| IciTF.norm("#{u.first_name} #{u.last_name}") }
  missing = IciTF.internal_testers.reject { |n| found.include?(IciTF.norm(n)) }
  puts "  UYARI: ASC'de bulunamayan kullanıcı: #{missing.join(', ')}" if missing.any?
  puts "grup '#{group.name}': tüm buildler=#{group.has_access_to_all_builds}"

when 'public'
  desc = rest[0] or abort 'beta açıklaması gerekli'
  whats_new = rest[1] || IciTF::DEFAULT_WHATS_NEW
  app = app_for(bid) or abort 'app yok'
  ref = app_for(IciTF.reference_app)
  ref_rd = C.get("v1/apps/#{ref.id}/betaAppReviewDetail").body['data']['attributes']
             .slice('contactFirstName', 'contactLastName', 'contactPhone', 'contactEmail')
  ref_feedback = C.get("v1/apps/#{ref.id}/betaAppLocalizations").body['data'].first['attributes']['feedbackEmail']
  puts "=== #{app.name}"

  step('beta review iletişim') do
    rd = C.get("v1/apps/#{app.id}/betaAppReviewDetail").body['data']
    C.patch("v1/betaAppReviewDetails/#{rd['id']}",
            { data: { type: 'betaAppReviewDetails', id: rd['id'], attributes: ref_rd.merge('demoAccountRequired' => false) } })
  end

  step('beta açıklama + feedback e-postası') do
    locs = C.get("v1/apps/#{app.id}/betaAppLocalizations").body['data']
    en = locs.find { |l| l['attributes']['locale'] == 'en-US' }
    attrs = { description: desc, feedbackEmail: ref_feedback }
    if en
      C.patch("v1/betaAppLocalizations/#{en['id']}", { data: { type: 'betaAppLocalizations', id: en['id'], attributes: attrs } })
    else
      C.post('v1/betaAppLocalizations', { data: { type: 'betaAppLocalizations', attributes: attrs.merge(locale: 'en-US'),
                                                  relationships: { app: { data: { type: 'apps', id: app.id } } } } })
    end
  end

  build = builds(app, 10).select { |b| b.processing_state == 'VALID' }
                         .max_by { |b| [Gem::Version.new(b.app_version), b.version.to_i] }
  abort '  VALID build yok' unless build
  puts "  build: #{build.app_version}(#{build.version})"

  step('what to test') do
    bls = C.get("v1/builds/#{build.id}/betaBuildLocalizations").body['data']
    en = bls.find { |l| l['attributes']['locale'] == 'en-US' }
    if en
      C.patch("v1/betaBuildLocalizations/#{en['id']}", { data: { type: 'betaBuildLocalizations', id: en['id'], attributes: { whatsNew: whats_new } } })
    else
      C.post('v1/betaBuildLocalizations', { data: { type: 'betaBuildLocalizations', attributes: { locale: 'en-US', whatsNew: whats_new },
                                                    relationships: { build: { data: { type: 'builds', id: build.id } } } } })
    end
  end

  group = app.get_beta_groups.find { |g| !g.is_internal_group && g.name == IciTF::PUBLIC_GROUP }
  step('external grup + public link') do
    unless group
      C.post('v1/betaGroups', { data: { type: 'betaGroups',
                                        attributes: { name: IciTF::PUBLIC_GROUP, isInternalGroup: false,
                                                      publicLinkEnabled: true, publicLinkLimitEnabled: false },
                                        relationships: { app: { data: { type: 'apps', id: app.id } } } } })
      group = app.get_beta_groups.find { |g| !g.is_internal_group && g.name == IciTF::PUBLIC_GROUP }
    end
  end
  abort '  public grup açılamadı' unless group

  step('build gruba eklendi') do
    C.post("v1/betaGroups/#{group.id}/relationships/builds", { data: [{ type: 'builds', id: build.id }] })
  end

  step('beta incelemeye gönderildi') do
    C.post('v1/betaAppReviewSubmissions', { data: { type: 'betaAppReviewSubmissions',
                                                     relationships: { build: { data: { type: 'builds', id: build.id } } } } })
  end

  group = app.get_beta_groups.find { |g| g.id == group.id }
  sub = (C.get("v1/builds/#{build.id}/betaAppReviewSubmission").body['data'] rescue nil)
  puts "  inceleme durumu: #{sub ? sub['attributes']['betaReviewState'] : '?'}"
  puts "  PUBLIC LINK: #{group.public_link}"

else
  abort "bilinmeyen komut: #{cmd}"
end
