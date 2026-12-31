# frozen_string_literal: true

require "test_helper"

class RecordingStudioViewsTest < Minitest::Test
  def test_version_matches_release
    assert_equal "0.18.0", ::RecordingStudioViews::VERSION
  end

  def test_engine_exists
    assert_kind_of Class, ::RecordingStudioViews::Engine
  end

  def test_gemspec_pins_recording_studio_7
    gemspec = File.read(File.expand_path("../recording_studio_views.gemspec", __dir__))

    assert_includes gemspec, 'spec.add_dependency "recording_studio", ">= 7.0", "< 8.0"'
    refute_includes gemspec, ">= 6.1.0"
    refute_includes gemspec, ">= 6.3.0"
    refute_includes gemspec, "~> 4.2"
    refute_includes gemspec, ">= 4.2"
    assert_includes gemspec, 'spec.add_dependency "recording_studio_logs", ">= 0.8.0", "< 1.0"'
    refute_includes gemspec, '">= 0.4.0", "< 1.0"'
    assert_includes gemspec, 'spec.add_dependency "device_detector"'
    assert_includes gemspec, 'spec.add_dependency "maxmind-db"'
    refute_includes gemspec, "geocoder"
  end

  def test_gemspec_excludes_cursor_config
    spec = Gem::Specification.load(File.expand_path("../recording_studio_views.gemspec", __dir__))
    cursor_files = spec.files.select { |path| path == ".cursor" || path.split("/").include?(".cursor") }

    assert_empty cursor_files, "gemspec must not package .cursor/ (got #{cursor_files.inspect})"
  end

  def test_cursor_environment_is_repo_managed_without_snapshot
    path = File.expand_path("../.cursor/environment.json", __dir__)
    json = JSON.parse(File.read(path))

    assert_equal "recording-studio-views", json["name"]
    assert_equal ".cursor/install.sh", json["install"]
    assert_equal ".cursor/start.sh", json["start"]
    refute json.key?("snapshot"), "snapshot pins a Personal build and skips install"
    refute json.key?("agentCanUpdateSnapshot")
  end

  def test_cursor_install_still_fetches_skills
    install_script = File.read(File.expand_path("../.cursor/install.sh", __dir__))

    assert_includes install_script, "fetch-skills.sh"
  end

  def test_dummy_gemfile_pins_core_7_github_tags
    gemfile = File.read(File.expand_path("dummy/Gemfile", __dir__))
    root_gemfile = File.read(File.expand_path("../Gemfile", __dir__))
    assert_includes gemfile, gem_pin("recording_studio", "~> 7.8", "RecordingStudio", "v7.17.0")
    assert_includes root_gemfile, gem_pin("flat_pack", "~> 0.5", "flatpack", "v0.5.42")
    assert_includes root_gemfile, gem_pin("recording_studio", "~> 7.8", "RecordingStudio", "v7.17.0")
    refute_includes gemfile, 'tag: "v7.8.0"'
    refute_includes root_gemfile, 'tag: "v7.8.0"'
    refute_includes gemfile, 'tag: "v7.7.0"'
    refute_includes root_gemfile, 'tag: "v7.7.0"'
    refute_includes gemfile, 'tag: "v0.2.0"'
    refute_includes root_gemfile, 'tag: "v0.2.0"'
    refute_includes gemfile, 'tag: "v0.1.377"'
    refute_includes root_gemfile, 'tag: "v0.1.377"'
    refute_includes gemfile, 'tag: "v7.3.0"'
    refute_includes root_gemfile, 'tag: "v7.3.0"'
    refute_includes gemfile, 'tag: "v7.0.0"'
    refute_includes root_gemfile, 'tag: "v7.0.0"'
    refute_includes gemfile, 'tag: "v0.1.356"'
    refute_includes root_gemfile, 'tag: "v0.1.356"'
    assert_includes gemfile, gem_pin("recording_studio_logs", "~> 0.10", "RecordingStudio_logs", "v0.10.0")
    assert_includes root_gemfile, gem_pin("recording_studio_logs", "~> 0.10", "RecordingStudio_logs", "v0.10.0")
    refute_includes gemfile, 'tag: "v0.9.0"'
    refute_includes root_gemfile, 'tag: "v0.9.0"'
    refute_includes gemfile, 'tag: "v0.8.1"'
    refute_includes root_gemfile, 'tag: "v0.8.1"'
    refute_includes root_gemfile, 'tag: "v0.8.0"'
    metrics = gem_pin("recording_studio_metrics", "~> 0.12", "RecordingStudio_metrics", "v0.12.0")
    assert_includes gemfile, metrics
    assert_includes root_gemfile, metrics
    refute_includes gemfile, 'tag: "v0.9.1"'
    refute_includes root_gemfile, 'tag: "v0.9.1"'
    refute_includes gemfile, 'tag: "v0.9.2"'
    refute_includes root_gemfile, 'tag: "v0.9.2"'
    refute_includes gemfile, 'tag: "v6.7.0"'
    refute_includes root_gemfile, 'tag: "v6.7.0"'
    refute_includes gemfile, 'tag: "v0.7.4"'
    refute_includes root_gemfile, 'tag: "v0.7.4"'
    refute_includes gemfile, 'tag: "v6.5.0"'
    refute_includes root_gemfile, 'tag: "v6.5.0"'
    refute_includes gemfile, 'tag: "v0.1.341"'
    refute_includes root_gemfile, 'tag: "v0.1.341"'
    refute_includes gemfile, 'tag: "v0.7.3"'
    refute_includes root_gemfile, 'tag: "v0.7.3"'
    refute_includes gemfile, 'tag: "v4.7.0"'
    refute_includes root_gemfile, 'tag: "v4.7.0"'
    refute_includes gemfile, 'tag: "v4.6.0"'
    refute_includes gemfile, 'tag: "v4.5.0"'
    refute_includes gemfile, 'tag: "v0.6.1"'
    refute_includes root_gemfile, 'tag: "v0.6.1"'
    assert_includes gemfile, gem_pin("recording_studio_accessible", "~> 0.71", "RecordingStudio_accessible", "v0.71.0")
    refute_includes gemfile, 'tag: "v0.58.0"'
    refute_includes gemfile, 'tag: "v0.48.0"'
    refute_includes gemfile, 'tag: "v0.45.1"'
    admin = gem_pin("recording_studio_admin", "~> 2.34", "RecordingStudio_admin", "v2.34.1")
    assert_includes gemfile, admin
    refute_includes gemfile, 'tag: "v2.19.1"'
    refute_includes gemfile, 'tag: "v2.19.0"'
    refute_includes gemfile, 'tag: "v2.18.0"'
    refute_includes gemfile, 'tag: "v0.43.1"'
    refute_includes gemfile, 'tag: "v2.16.0"'
    refute_includes gemfile, 'tag: "v0.24.2"'
    refute_includes gemfile, 'tag: "v2.10.0"'
    routes = File.read(File.expand_path("dummy/config/routes.rb", __dir__))
    assert_includes routes, "recording_studio_admin_for :admin, at: \"/admin\", root_section: :views"
    assert_includes routes, 'mount RecordingStudioAccessible::Engine, at: "/admin/access"'
    assert_includes gemfile, gem_pin("recording_studio_orderable", "~> 0.13", "RecordingStudio_orderable", "v0.13.0")
    trashable = gem_pin("recording_studio_trashable", "~> 1.3", "RecordingStudio_trashable", "v1.4.0")
    assert_includes gemfile, "#{trashable}, require: false"
    refute_includes gemfile, 'tag: "v1.3.0", require: false'
    refute_includes gemfile, 'tag: "v1.0.2", require: false'
    refute_includes gemfile, 'tag: "v1.0.0", require: false'
    refute_includes gemfile, 'tag: "v0.17.0", require: false'
    refute_includes gemfile, 'tag: "v0.14.0", require: false'
    refute_includes gemfile, 'tag: "v0.12.3", require: false'
    refute_includes gemfile, 'tag: "v0.11.0", require: false'
    refute_includes gemfile, 'tag: "v0.10.1"'
    root_switchable = gem_pin(
      "recording_studio_root_switchable", "~> 0.23", "RecordingStudio_root_switchable", "v0.23.0"
    )
    assert_includes gemfile, root_switchable
    refute_includes gemfile, 'tag: "v0.17.0"'
    refute_includes gemfile, 'tag: "v0.16.0"'
    refute_includes gemfile, 'tag: "v0.15.1"'
    refute_includes gemfile, 'tag: "v0.15.0"'
    refute_includes gemfile, 'tag: "v0.11.7"'
    refute_includes gemfile, 'tag: "v0.9.7"'
    assert_includes gemfile, gem_pin("recording_studio_cache", "~> 0.11", "RecordingStudio_cache", "v0.11.0")
    refute_includes gemfile, 'tag: "v0.8.0"'
    refute_includes gemfile, 'tag: "v0.7.0"'
    refute_includes gemfile, 'tag: "v0.6.3"'
    refute_includes gemfile, 'tag: "v0.5.0"'
    refute_includes gemfile, 'tag: "v0.5.1"'
    assert_includes gemfile, gem_pin("flat_pack", "~> 0.5", "flatpack", "v0.5.42")
    refute_includes gemfile, 'tag: "v0.1.254"'
    refute_includes gemfile, 'tag: "v0.1.196"'
    refute_includes gemfile, "recording_studio/v3.0.0"
    refute_includes gemfile, 'tag: "v4.4.0"'
    refute_includes gemfile, 'tag: "v4.3.0"'
    refute_includes gemfile, 'tag: "v4.2.2"'
    refute_includes gemfile, 'tag: "v4.2.1"'
    refute_includes gemfile, 'tag: "v4.2.0"'
    refute_includes gemfile, 'tag: "v0.1.177"'
    refute_includes gemfile, 'tag: "v0.1.133"'
    refute_includes gemfile, 'tag: "0.3.1"'
  end

  def test_dummy_schema_includes_accessible_depends_on_recording_id
    schema = File.read(File.expand_path("dummy/db/schema.rb", __dir__))
    migration = File.read(
      File.expand_path(
        "dummy/db/migrate/20260911024811_add_depends_on_recording_id_to_recording_studio_accesses.rb",
        __dir__
      )
    )

    assert_includes schema, 't.uuid "depends_on_recording_id"'
    assert_includes schema, "index_recording_studio_accesses_on_depends_on_recording_id"
    assert_includes migration, "add_column :recording_studio_accesses, :depends_on_recording_id, :uuid"
    assert_includes schema, 'create_table "recording_studio_access_invitations"'
    assert_includes schema, "idx_rs_access_invitations_token_digest"
    invitation_migration = File.read(
      File.expand_path(
        "dummy/db/migrate/20261001000011_create_recording_studio_access_invitations.rb",
        __dir__
      )
    )
    assert_includes invitation_migration, "create_table :recording_studio_access_invitations"
    assert_includes schema, 't.datetime "purge_at"'
    assert_includes schema, "idx_rs_recordings_due_purge_at"
    purge_migration = File.read(
      File.expand_path(
        "dummy/db/migrate/20261113180000_add_purge_at_to_recording_studio_recordings.rb",
        __dir__
      )
    )
    assert_includes purge_migration, "add_column :recording_studio_recordings, :purge_at, :datetime"
    assert_includes schema, 't.string "role", default: "view", null: false'
    refute_includes schema, 't.integer "role", default: 0, null: false'
    role_migration = Dir.glob(
      File.expand_path("dummy/db/migrate/*_change_recording_studio_accesses_role_to_string.rb", __dir__)
    ).max
    assert role_migration, "expected role-column migration in dummy db/migrate"
    assert_includes File.read(role_migration), "change_column :recording_studio_accesses, :role, :string"

    assert_includes schema, 'create_table "recording_studio_access_constraints"'
    assert_includes schema, 'create_table "recording_studio_access_rules"'
    assert_includes schema, "index_recording_studio_access_constraints_on_action"
    assert_includes schema, "index_recording_studio_access_rules_on_action"
    assert_includes schema, 't.uuid "root_recording_id", null: false'
    assert_includes schema, "index_rs_events_on_root_and_timeline"
    constraint_migration = Dir.glob(
      File.expand_path("dummy/db/migrate/*_create_recording_studio_access_constraints.rb", __dir__)
    ).max
    rule_migration = Dir.glob(
      File.expand_path("dummy/db/migrate/*_create_recording_studio_access_rules.rb", __dir__)
    ).max
    assert constraint_migration, "expected access constraints migration in dummy db/migrate"
    assert rule_migration, "expected access rules migration in dummy db/migrate"
    assert_includes File.read(constraint_migration), "create_table :recording_studio_access_constraints"
    assert_includes File.read(rule_migration), "create_table :recording_studio_access_rules"
  end

  def test_template_does_not_ship_copied_core_hooks_or_base_service
    refute File.exist?(File.expand_path("../lib/recording_studio_views/hooks.rb", __dir__))
    refute File.exist?(File.expand_path("../lib/recording_studio_views/services/base_service.rb", __dir__))
    refute File.exist?(File.expand_path("../lib/recording_studio_views/services/example_service.rb", __dir__))
  end

  def test_viewable_capability_wraps_include_for_and_is_not_enabled_globally
    source = File.read(File.expand_path("../lib/recording_studio_views/capabilities/viewable.rb", __dir__))

    assert_includes source, "def self.to(**)"
    assert_includes source, "RecordingStudio::Capabilities.include_for(:viewable, **)"
    refute_includes source, "enable_capability"
    refute_includes source, "set_capability_options"
    refute RecordingStudio.capability_enabled?(:viewable, for: "Folder")
    refute RecordingStudio.capability_enabled?(:viewable, for: "Workspace")
  end

  def test_dummy_app_uses_flat_pack_sidebar_layout
    application_controller_path = File.expand_path("dummy/app/controllers/application_controller.rb", __dir__)
    controller_source = File.read(application_controller_path)
    layout_source = File.read(File.expand_path("dummy/app/views/layouts/flat_pack_sidebar.html.erb", __dir__))
    sidebar_source = File.read(File.expand_path("dummy/app/views/layouts/flat_pack/_sidebar.html.erb", __dir__))
    top_nav_source = File.read(File.expand_path("dummy/app/views/layouts/flat_pack/_top_nav.html.erb", __dir__))

    refute_includes controller_source, "include RecordingStudio::UsesDefaultLayout"
    assert_includes controller_source, "devise_controller? ? \"application\""
    assert_includes controller_source, '"flat_pack_sidebar"'
    assert_includes layout_source, "FlatPack::SidebarLayout::Component"
    assert_includes layout_source, "storage_key: \"flat-pack-sidebar-layout\""
    assert_includes layout_source, "flat_pack_page_nav_tag"
    assert_includes layout_source, "recording_studio_track_views"
    assert_includes sidebar_source, "FlatPack::Sidebar::Component"
    assert_includes top_nav_source, "recording_studio_root_switch_dropdown"
  end

  def test_dummy_importmap_boots_turbo_stimulus_and_admin_controllers
    importmap = File.read(File.expand_path("dummy/config/importmap.rb", __dir__))
    application_js = File.read(File.expand_path("dummy/app/javascript/application.js", __dir__))

    assert_includes importmap, 'pin "@hotwired/turbo-rails", to: "turbo.min.js"'
    assert_includes importmap, "recording_studio_admin/controllers"
    refute_includes importmap, "flat_pack/heroicons"
    refute_includes importmap, "icon_controller"
    assert_includes application_js, 'import "@hotwired/turbo-rails"'
    install_page = File.read(File.expand_path("dummy/install_page.html", __dir__))
    refute_includes install_page, "flat_pack/heroicons"
    refute_includes install_page, "icon_controller"
  end

  def test_dummy_login_layout_keeps_flatpack_assets_without_tight_main_offset
    application_layout = File.read(File.expand_path("dummy/app/views/layouts/application.html.erb", __dir__))

    assert_includes application_layout, '<html data-theme="rounded">'
    assert_includes application_layout, 'stylesheet_link_tag "flat_pack/variables"'
    assert_includes application_layout, 'stylesheet_link_tag "flat_pack/application"'
    assert_includes application_layout, 'stylesheet_link_tag "flat_pack/rich_text"'
    assert_includes application_layout, "javascript_importmap_tags"
    assert_includes application_layout, "min-h-screen"
    refute_includes application_layout, "mt-28"
    refute_includes application_layout, "flat_pack_sidebar"
  end

  def test_dummy_tailwind_keeps_flatpack_theme_selection_in_flatpack
    tailwind_source = File.read(File.expand_path("dummy/app/assets/tailwind/application.css", __dir__))

    assert_includes tailwind_source, "../../../vendor/engines/flat_pack/app/components"
    assert_includes tailwind_source, "../../../vendor/engines/recording_studio/app/views"
    assert_includes tailwind_source, "../../../vendor/engines/recording_studio_admin/app/views"
    refute_includes tailwind_source, "vendor/bundle/**/flatpack/app/components"
    refute_includes tailwind_source, "recordingstudio-*"
    refute_includes tailwind_source, "@theme"
    refute_includes tailwind_source, ":root {"
    refute_includes tailwind_source, "--color-fp-primary"

    head_partial = File.read(
      File.expand_path("dummy/app/views/recording_studio/_default_layout_head.html.erb", __dir__)
    )
    assert_includes head_partial, 'stylesheet_link_tag "flat_pack/application"'

    rake_task = File.read(File.expand_path("dummy/lib/tasks/tailwindcss.rake", __dir__))
    assert_includes rake_task, "FlatPack::Engine.root"
    assert_includes rake_task, "RecordingStudio::Engine.root"
    assert_includes rake_task, "RecordingStudioAdmin::Engine.root"
    assert_includes rake_task, "tailwindcss:link_engine_sources"
  end

  def test_recording_studio_keeps_strict_recordable_declarations_enabled
    initializer_path = File.expand_path("dummy/config/initializers/recording_studio.rb", __dir__)
    initializer_source = File.read(initializer_path)

    assert_includes initializer_source, "config.require_recordable_declarations = true"
    assert_includes initializer_source,
                    "config.recordable_types = [ \"Workspace\", \"Folder\", \"Page\", \"AdminRoot\" ]"
    refute_includes initializer_source, "config.include_children"
    refute_includes initializer_source, "config.features."
    refute_includes initializer_source, "v3"
  end

  def test_dummy_readme_explains_dummy_app_purpose
    readme_path = File.expand_path("dummy/README.md", __dir__)
    readme_source = File.read(readme_path)

    assert_includes readme_source, "This Rails app exists to validate Recording Studio Views in a real host application"
    assert_includes readme_source, "/recording_studio"
    assert_includes readme_source, "redirects to `/`"
    refute_includes readme_source, "flat_pack_sidebar"
  end

  def test_product_readme_is_the_template_guide
    readme = File.read(File.expand_path("../README.md", __dir__))

    assert_includes readme, "RecordingStudio"
    assert_includes readme, ">= 7.0"
    assert_includes readme, "< 8.0"
    assert_includes readme, "dummy GitHub tag `v7.17.0`"
    refute_includes readme, "dummy GitHub tag `v7.8.0`"
    refute_includes readme, "dummy GitHub tag `v7.7.0`"
    refute_includes readme, "dummy GitHub tag `v7.3.0`"
    refute_includes readme, "dummy GitHub tag `v7.0.0`"
    refute_includes readme, "dummy GitHub tag `v6.7.0`"
    refute_includes readme, "dummy GitHub tag `v6.5.0`"
    refute_includes readme, "dummy GitHub tag `v4.7.0`"
    refute_includes readme, "~> 4.2"
    refute_includes readme, "dummy GitHub tag `v4.6.0`"
    refute_includes readme, "dummy GitHub tag `v4.5.0`"
    assert_includes readme, "dummy GitHub tag `v0.5.42`"
    refute_includes readme, "dummy GitHub tag `v0.2.0`"
    refute_includes readme, "dummy GitHub tag `v0.1.377`"
    refute_includes readme, "dummy GitHub tag `v0.1.356`"
    refute_includes readme, "dummy GitHub tag `v0.1.341`"
    refute_includes readme, "dummy GitHub tag `v0.1.254`"
    refute_includes readme, "dummy GitHub tag `v0.1.196`"
    assert_includes readme, "dummy GitHub tag `v0.71.0`"
    refute_includes readme, "dummy GitHub tag `v0.58.0`"
    refute_includes readme, "dummy GitHub tag `v0.48.0`"
    refute_includes readme, "dummy GitHub tag `v0.45.1`"
    refute_includes readme, "dummy GitHub tag `v0.43.1`"
    refute_includes readme, "dummy GitHub tag `v0.32.0`"
    refute_includes readme, "dummy GitHub tag `v0.24.2`"
    refute_includes readme, "dummy GitHub tag `v0.18.0`"
    assert_includes readme, "dummy GitHub tag `v1.4.0`"
    refute_includes readme, "dummy GitHub tag `v1.3.0`"
    refute_includes readme, "dummy GitHub tag `v1.0.2`"
    refute_includes readme, "dummy GitHub tag `v1.0.0`"
    refute_includes readme, "dummy GitHub tag `v0.14.0`"
    refute_includes readme, "dummy GitHub tag `v0.12.3`"
    assert_includes readme, "dummy GitHub tag `v0.23.0`"
    refute_includes readme, "dummy GitHub tag `v0.17.0`"
    refute_includes readme, "dummy GitHub tag `v0.16.0`"
    refute_includes readme, "dummy GitHub tag `v0.15.1`"
    refute_includes readme, "dummy GitHub tag `v0.15.0`"
    refute_includes readme, "dummy GitHub tag `v0.11.7`"
    assert_includes readme, "dummy GitHub tag `v0.12.0`"
    refute_includes readme, "dummy GitHub tag `v0.10.1`"
    refute_includes readme, "dummy GitHub tag `v0.9.7`"
    assert_includes readme, ">= 0.8.0"
    refute_includes readme, "dummy GitHub tag `v0.8.2`"
    refute_includes readme, "dummy GitHub tag `v0.8.1`"
    assert_includes readme, "dummy GitHub tag `v0.11.0`"
    refute_includes readme, "dummy GitHub tag `v0.8.0`"
    refute_includes readme, "dummy GitHub tag `v0.9.2`"
    refute_includes readme, "dummy GitHub tag `v0.9.1`"
    assert_includes readme, "dummy GitHub tag `v0.10.0`"
    refute_includes readme, "dummy GitHub tag `v0.9.0`"
    refute_includes readme, "dummy GitHub tag `v0.7.4`"
    refute_includes readme, "dummy GitHub tag `v0.7.3`"
    refute_includes readme, "dummy GitHub tag `v0.6.1`"
    assert_includes readme, "dummy GitHub tag `v2.34.1`"
    refute_includes readme, "dummy GitHub tag `v2.19.1`"
    refute_includes readme, "dummy GitHub tag `v2.19.0`"
    assert_includes readme, "dummy GitHub tag `v0.13.0`"
    refute_includes readme, "dummy GitHub tag `v2.18.0`"
    refute_includes readme, "dummy GitHub tag `v2.16.0`"
    refute_includes readme, "dummy GitHub tag `v2.13.0`"
    refute_includes readme, "dummy GitHub tag `v2.10.0`"
    refute_includes readme, "dummy GitHub tag `v2.6.2`"
    refute_includes readme, "dummy GitHub tag `v0.7.1`"
    refute_includes readme, "dummy GitHub tag `v0.7.0`"
    refute_includes readme, "dummy GitHub tag `v0.6.3`"
    refute_includes readme, "dummy GitHub tag `v0.5.0`"
    refute_includes readme, "dummy GitHub tag `v0.5.1`"
    refute_includes readme, "dummy GitHub tag `v4.4.0`"
    refute_includes readme, "dummy GitHub tag `v4.3.0`"
    refute_includes readme, "dummy GitHub tag `v4.2.2`"
    refute_includes readme, "dummy GitHub tag `v4.2.1`"
    refute_includes readme, "dummy GitHub tag `v4.2.0`"
    refute_includes readme, "v0.1.177"
    refute_includes readme, "v0.1.133"
    refute_includes readme, "v3 declarations"
    refute_includes readme, "RecordingStudio v3"
    refute_includes readme, "ExampleService"
    refute_includes readme, "recording_studio/v3.0.0"
  end

  def test_dummy_home_page_describes_views
    view_path = File.expand_path("dummy/app/views/home/index.html.erb", __dir__)
    view_source = File.read(view_path)

    assert_includes view_source, 'title: "Page views"'
    assert_includes view_source, "recording_studio_track_views"
    assert_includes view_source, "FlatPack::Card::Component"
    assert_includes view_source, "background: :shaded"
    refute_includes view_source, "style: :shaded"
    refute_includes view_source, "style: :default"
    refute_includes view_source, "dummy_page_nav"
    refute_includes view_source, "flat_pack_page_nav"
    refute_includes view_source, "Template Demo"
    refute_includes view_source, 'title: "Demo"'
    refute_includes view_source, "FlatPack::Breadcrumb::Component"
  end

  def test_dummy_docs_pages_use_minimal_flatpack_documentation_components
    docs_view_paths = Dir[File.expand_path("dummy/app/views/docs/*.html.erb", __dir__)].reject do |view_path|
      File.basename(view_path).start_with?("_")
    end
    refute_empty docs_view_paths

    docs_view_paths.each do |view_path|
      view_source = File.read(view_path)

      assert_includes view_source, "flat_pack_page_nav"
      assert_includes view_source, "content_for :title"
      assert_includes view_source, "style: :default"
      assert_includes view_source, "back_href: root_path"
      refute_includes view_source, "dummy_page_nav"
      assert_includes view_source, "FlatPack::PageTitle::Component"
      refute_includes view_source, "FlatPack::Card::Component"
      refute_includes view_source, "FlatPack::Breadcrumb::Component"
    end

    methods_view = File.read(File.expand_path("dummy/app/views/docs/methods.html.erb", __dir__))
    assert_includes methods_view, "FlatPack::SectionTitle::Component"
    assert_includes methods_view, "FlatPack::CodeBlock::Component"

    gem_views_view = File.read(File.expand_path("dummy/app/views/docs/gem_views.html.erb", __dir__))
    assert_includes gem_views_view, "FlatPack::Table::Component"
    refute_includes gem_views_view, "FlatPack::List::Component"

    recordable_types_view = File.read(File.expand_path("dummy/app/views/docs/recordable_types.html.erb", __dir__))
    assert_includes recordable_types_view, "FlatPack::List::Component"
    refute_includes recordable_types_view, "v3 parent/root"

    recordings_tree_view = File.read(File.expand_path("dummy/app/views/docs/recordings_tree.html.erb", __dir__))
    assert_includes recordings_tree_view, "FlatPack::Tree::Component"
    refute_includes recordings_tree_view, "Current structure"
    refute_includes recordings_tree_view, "This tree is generated from RecordingStudio::Recording records"
  end

  def test_dummy_recordings_tree_view_omits_structure_section_copy
    recordings_tree_view = File.read(File.expand_path("dummy/app/views/docs/recordings_tree.html.erb", __dir__))

    assert_includes recordings_tree_view, 'title: "Recordings tree"'
    assert_includes recordings_tree_view, "FlatPack::Tree::Component"
    recording_tree_partial = File.read(File.expand_path("dummy/app/views/docs/_recording_tree_node.html.erb", __dir__))
    assert_includes recording_tree_partial, "parent_builder.node"
    refute_includes recordings_tree_view, "Current structure"
    refute_includes recordings_tree_view, "This tree is generated from RecordingStudio::Recording records"
  end

  def test_dummy_back_screens_register_flat_pack_page_nav
    paths = %w[
      dummy/app/views/folders/show.html.erb
      dummy/app/views/workspace_searches/show.html.erb
    ].map { |path| File.expand_path(path, __dir__) }

    paths.each do |path|
      view_source = File.read(path)

      assert_includes view_source, "flat_pack_page_nav"
      assert_includes view_source, "content_for :title"
      assert_includes view_source, "style: :default"
      assert_includes view_source, "back_href: root_path"
      refute_includes view_source, "dummy_page_nav"
    end

    helper = File.read(File.expand_path("dummy/app/helpers/application_helper.rb", __dir__))
    refute_includes helper, "def dummy_page_nav"
  end

  def gem_pin(name, constraint, repo, tag)
    %(gem "#{name}", "#{constraint}", github: "bowerbird-app/#{repo}", tag: "#{tag}")
  end

  def test_engine_does_not_ship_a_home_view
    view_path = File.expand_path("../app/views/recording_studio_views/home/index.html.erb", __dir__)

    refute File.exist?(view_path)
  end
end
