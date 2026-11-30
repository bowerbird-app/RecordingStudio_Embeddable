# This file should ensure the existence of records required to run the application in every environment (production,
# development, test). The code here should be idempotent so that it can be executed at any point in every environment.
# The data can then be loaded with the bin/rails db:seed command (or created alongside the database with db:setup).

# Create the admin user
user = User.find_or_create_by!(email: "admin@admin.com") do |u|
  u.password = "Password"
  u.password_confirmation = "Password"
end

viewer = User.find_or_create_by!(email: "viewer@admin.com") do |u|
  u.password = "Password"
  u.password_confirmation = "Password"
end

# Create the workspace recordable
workspace = Workspace.find_or_create_by!(name: "Studio Workspace")
folder = Folder.find_or_create_by!(name: "Product Docs")
page = Page.find_or_create_by!(title: "Getting Started")
# Recordables are immutable snapshots — prefer create / update_all over save!.
article = Article.find_by(title: "Spring release")
if article.blank?
  legacy_article = Article.find_by(title: "Article Requires Publishable")
  if legacy_article
    Article.where(id: legacy_article.id).update_all(title: "Spring release")
    article = Article.find(legacy_article.id)
  else
    article = Article.create!(title: "Spring release")
  end
end
document = Document.find_by(title: "Workspace notes")
if document.blank?
  legacy_document = Document.find_by(title: "Document Publishable Only")
  if legacy_document
    Document.where(id: legacy_document.id).update_all(title: "Workspace notes")
    document = Document.find(legacy_document.id)
  else
    document = Document.create!(title: "Workspace notes")
  end
end

Page.where(id: page.id).update_all(description: "Walk through workspace setup, embed codes, and how guests see a published page.")
Article.where(id: article.id).update_all(description: "What changed in the spring workspace release, including embed codes and guest publish flow.")
Document.where(id: document.id).update_all(description: "Brand colors, type, and asset rules for published pages.")

# Create the root recording
root_recording = RecordingStudio.create_root_recording!(workspace, actor: user)

folder_recording = RecordingStudio::Recording.unscoped.find_or_create_by!(
  root_recording_id: root_recording.id,
  parent_recording_id: root_recording.id,
  recordable: folder
)

page_recording = RecordingStudio::Recording.unscoped.find_or_create_by!(
  root_recording_id: root_recording.id,
  parent_recording_id: folder_recording.id,
  recordable: page
)
page_recording.ensure_embed!(actor: user, enabled: true, allowed_embedder_domains: ["example.com"]) if page_recording.respond_to?(:ensure_embed!)

article_recording = RecordingStudio::Recording.unscoped.find_or_create_by!(
  root_recording_id: root_recording.id,
  parent_recording_id: folder_recording.id,
  recordable: article
)
article_recording.ensure_embed!(actor: user, enabled: true, allowed_embedder_domains: ["example.com"]) if
  article_recording.respond_to?(:ensure_embed!) && article_recording.embeddable?

document_recording = RecordingStudio::Recording.unscoped.find_or_create_by!(
  root_recording_id: root_recording.id,
  parent_recording_id: folder_recording.id,
  recordable: document
)

widget = Widget.find_by(title: "Hello") || Widget.create!(title: "Hello", prompt: "Send a note. We read every one.")
Widget.where(id: widget.id).update_all(prompt: "Send a note. We read every one.")
widget_recording = RecordingStudio::Recording.unscoped.find_or_create_by!(
  root_recording_id: root_recording.id,
  parent_recording_id: folder_recording.id,
  recordable: widget
)
if widget_recording.respond_to?(:ensure_embed!)
  widget_embed = widget_recording.ensure_embed!(actor: user, enabled: true, floating_enabled: true)
  RecordingStudioEmbeddable::Embed.where(id: widget_embed.id).update_all(
    enabled: true,
    floating_enabled: true,
    allowed_embedder_domains: ["partner.example.test", "example.com"],
    floating: {
      "position" => "bottom-right"
    }
  )
end

# Site AdminRoot for RecordingStudioApi admin HTML (/recording_studio_api/admin_api*).
# RootSwitchable defaults to this root when the actor can view it.
admin_root = AdminRoot.find_or_create_by!(name: "Admin")
admin_root_recording = RecordingStudio.create_root_recording!(admin_root, actor: user)
unless RecordingStudioAccessible.authorized?(actor: user, recording: admin_root_recording, role: :admin)
  admin_bootstrap = RecordingStudioAccessible.bootstrap_owner_access!(
    recording: admin_root_recording,
    actor: user
  )
  raise admin_bootstrap.error unless admin_bootstrap.success?
end
RecordingStudioApi::Admin::ApiAuthorization.provision!(
  api: :public,
  root_recording: admin_root_recording,
  actor: user
)

# First admin on an empty owned root must bootstrap — grant_access alone fails
# with "Not authorized to manage access" when nobody can manage yet.
unless RecordingStudioAccessible.authorized?(actor: user, recording: root_recording, role: :admin)
  bootstrap = RecordingStudioAccessible.bootstrap_owner_access!(
    recording: root_recording,
    actor: user
  )
  raise bootstrap.error unless bootstrap.success?
end

# Further invites use grant_access with the bootstrapped admin as manager.
unless RecordingStudioAccessible.authorized?(actor: viewer, recording: root_recording, role: :view)
  viewer_grant = RecordingStudioAccessible.grant_access(
    recording: root_recording,
    actor: viewer,
    role: :view,
    manager_actor: user
  )
  raise viewer_grant.error unless viewer_grant.success?
end

# Publish Getting Started + Spring release so dedicated public embed paths render
# (Embeddable require_publishable). After Accessible bootstrap so publish is authorized.
if page_recording.respond_to?(:currently_published?) && !page_recording.currently_published?
  RecordingStudioPublishable::Services::Publishables::Update.call(
    parent_recording: page_recording,
    actor: user,
    attributes: { slug: "getting-started", status: "published" }
  )
end

if article_recording.respond_to?(:currently_published?) && !article_recording.currently_published?
  RecordingStudioPublishable::Services::Publishables::Update.call(
    parent_recording: article_recording,
    actor: user,
    attributes: { slug: "spring-release", status: "published" }
  )
end

# Cover + gallery images on every embeddable example (Page + Article).
# Attachable APIs only. Runs after Accessible grants so upload authorization succeeds.
press_kit = [
  {
    file: "kiln-canister-hero.jpg",
    name: "Kiln canister",
    caption: "Hero, three-quarter",
    credit: "Studio North",
    alt_text: "Smoked glass canister with a brass lid on pale limestone"
  },
  {
    file: "kiln-canister-open.jpg",
    name: "Kiln canister, open",
    caption: "Lid set aside",
    credit: "Studio North",
    alt_text: "Smoked glass canister with the brass lid resting beside it"
  },
  {
    file: "kiln-canister-detail.jpg",
    name: "Kiln canister, detail",
    caption: "Brass lid",
    credit: "Studio North",
    alt_text: "Close view of the brass lid on the smoked glass canister"
  },
  {
    file: "kiln-canister-table.jpg",
    name: "Kiln canister, table",
    caption: "On the breakfast table",
    credit: "Studio North",
    alt_text: "Smoked glass canister on a linen table beside a cup and napkin"
  }
]
press_kit_dir = Rails.root.join("db/seed_images")
press_kit.each do |shot|
  path = press_kit_dir.join(shot[:file])
  raise "Missing seed image fixture: #{path}" unless path.file?
end

seed_blob_available = lambda do |recording|
  attachment = recording&.recordable
  next false unless attachment&.file&.attached?

  blob = attachment.file.blob
  blob.service.exist?(blob.key)
rescue StandardError
  false
end

seed_press_kit_on = lambda do |parent_recording|
  existing_images = parent_recording.images(per_page: 100).to_a
  press_kit.each do |shot|
    existing = existing_images.find { |recording| recording.recordable.original_filename == shot[:file] }
    next if existing && seed_blob_available.call(existing)

    existing&.remove_attachment(actor: user)

    image_recording = File.open(press_kit_dir.join(shot[:file]), "rb") do |io|
      parent_recording.import_attachment(
        io: io,
        filename: shot[:file],
        content_type: "image/jpeg",
        name: shot[:name],
        actor: user,
        source: "press_kit"
      )
    end
    raise "Could not import #{shot[:file]} onto #{parent_recording.id}" if image_recording.nil?
    raise "Imported #{shot[:file]} but blob is missing" unless seed_blob_available.call(image_recording)

    image_recording.revise_attachment_metadata(
      actor: user,
      caption: shot[:caption],
      credit: shot[:credit],
      alt_text: shot[:alt_text]
    )

    if ActiveStorage.variant_transformer
      RecordingStudioAttachable::PreprocessVariantsJob.perform_now(image_recording.recordable.id)
    end
  end
end

faq = Page.find_or_create_by!(title: "Visitor FAQ")
faq_recording = RecordingStudio::Recording.unscoped.find_or_create_by!(
  root_recording_id: root_recording.id,
  parent_recording_id: folder_recording.id,
  recordable: faq
)
faq_embed = if faq_recording.respond_to?(:ensure_embed!)
  created = faq_recording.ensure_embed!(actor: user, enabled: true, allowed_embedder_domains: ["news.example"])
  RecordingStudioEmbeddable::Embed.where(id: created.id).update_all(
    enabled: true,
    embed_url_strategy: "cdn",
    allowed_embedder_domains: ["news.example"],
    blocked_embedder_domains: ["spam.example"]
  )
  created
end

archive = Page.find_or_create_by!(title: "Old notes")
archive_recording = RecordingStudio::Recording.unscoped.find_or_create_by!(
  root_recording_id: root_recording.id,
  parent_recording_id: folder_recording.id,
  recordable: archive
)
if archive_recording.respond_to?(:ensure_embed!)
  archive_embed = archive_recording.ensure_embed!(actor: user, enabled: false)
  RecordingStudioEmbeddable::Embed.where(id: archive_embed.id).update_all(enabled: false, floating_enabled: false)
end

unless RecordingStudioEmbeddable::EmbeddableViewLog.where("metadata ->> 'seed' = ?", "admin_embeds").exists?
  # Leave the Getting Started embed without logs. The stats screen test
  # expects that embed's empty country state.
  seeded_embeds = [
    article_recording.embed,
    widget_recording.embed,
    faq_embed
  ].compact
  hosts = ["news.example", "partner.example.test", "blog.example"]
  countries = ["US", "GB", "AU"]
  seeded_embeds.each_with_index do |embed, index|
    parent = embed.parent_recording
    root_id = parent&.root_recording_id.presence || parent&.id
    hosts.each_with_index do |host, host_index|
      viewed_at = (index + host_index + 1).days.ago.change(hour: 15)
      RecordingStudioEmbeddable::EmbeddableViewLog.create!(
        embed: embed,
        embed_recording_id: embed.recording&.id,
        parent_recording_id: parent&.id,
        root_recording_id: root_id,
        parent_recordable_type: parent&.recordable_type,
        parent_recordable_id: parent&.recordable_id,
        referer_host: host,
        status: "rendered",
        viewed_at: viewed_at,
        arrived_at: viewed_at,
        bot: false,
        cache_hit: false,
        rate_limited: false,
        viewer_digest: "seed-#{embed.id}-#{host}",
        metadata: { "seed" => "admin_embeds", "country" => countries[host_index], "sample_rate" => 0.5 }
      )
    end
  end

  if faq_embed
    blocked_at = 2.days.ago.change(hour: 11)
    RecordingStudioEmbeddable::EmbeddableViewLog.create!(
      embed: faq_embed,
      embed_recording_id: faq_embed.recording&.id,
      parent_recording_id: faq_embed.parent_recording&.id,
      root_recording_id: faq_embed.parent_recording&.root_recording_id,
      referer_host: "spam.example",
      status: "forbidden",
      viewed_at: blocked_at,
      arrived_at: blocked_at,
      bot: false,
      cache_hit: false,
      rate_limited: false,
      viewer_digest: "seed-blocked",
      metadata: { "seed" => "admin_embeds", "country" => "US", "sample_rate" => 1 }
    )
  end
end


seed_press_kit_on.call(page_recording)
seed_press_kit_on.call(article_recording)

puts "Seeded: admin@admin.com / Password"
puts "Seeded: viewer@admin.com / Password"
puts "Seeded: AdminRoot 'Admin' with root recording ##{admin_root_recording.id}"
puts "Seeded: Workspace '#{workspace.name}' with root recording ##{root_recording.id}"
puts "Seeded: Folder '#{folder.name}' and page '#{page.title}'"
puts "Seeded: Article '#{article.title}' (embeddable + publishable + Attachable)"
puts "Seeded: Document '#{document.title}' (publishable enabled, embeddable not configured)"
puts "Seeded: Page public embed at /recording_studio_embeddable/embeds/#{page_recording.embed&.token}" if page_recording.respond_to?(:embed)
puts "Seeded: Article public embed at /recording_studio_embeddable/embeds/#{article_recording.embed&.token}" if
  article_recording.respond_to?(:embed)
puts "Seeded: Page + Article press kits (#{press_kit.size} images each) with Attachable direct URLs"
