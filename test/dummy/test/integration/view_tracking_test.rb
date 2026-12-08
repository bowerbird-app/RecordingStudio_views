# frozen_string_literal: true

require "test_helper"
require "devise/test/integration_helpers"
require "securerandom"

class ViewTrackingTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    sign_out :user if respond_to?(:sign_out)
    @user = password_user("views-test@example.com")
    Current.actor = @user
    @studio = Workspace.find_or_create_by!(name: "Studio Workspace")
    @client = Workspace.find_or_create_by!(name: "Client Workspace")
    @page = Page.find_or_create_by!(title: "Getting Started")
    @client_page = Page.find_or_create_by!(title: "Client Brief")
    @folder = Folder.find_or_create_by!(name: "Product Docs")
    @studio_root = RecordingStudio.create_root_recording!(@studio)
    @client_root = RecordingStudio.create_root_recording!(@client)
    allow_admin!(@user, @studio)
    allow_admin!(@user, @client)
    @folder_recording = find_or_record(@folder, @studio_root, @studio_root)
    @page_recording = find_or_record(@page, @studio_root, @folder_recording)
    @client_page_recording = find_or_record(@client_page, @client_root, @client_root)
    RecordingStudioViews::ViewLog.delete_all
    RecordingStudioViews::ViewReceipt.delete_all
    RecordingStudioViews::DailyViewSummary.delete_all
  end

  teardown do
    Current.actor = nil
  end

  test "shared helper tracks a page without a per-page helper call" do
    sign_in @user
    get page_path(@page)

    assert_response :success
    context = page_context
    assert context["dispatch"]
    refute_includes response.body, "record_page_view"
    assert_includes response.body, "data-recording-studio-views-context"
    refute_includes response.body, "</head>\n    <script"
    assert_includes response.body, "<body"
    refute_includes response.body, @user.id.to_s
    view = nil
    assert_difference -> { RecordingStudioViews::ViewLog.count }, 1 do
      view = ingest_from_last_page
    end
    assert_equal @page_recording.id, view.recording_id
    assert_equal @studio_root.id, view.root_recording_id
    assert_equal "Page", view.resource_type
    assert_equal "User", view.actor_type
    assert_equal @user.id.to_s, view.actor_id
  end

  test "collector stores masked ipv4 ipv6 and truncated user agent" do
    previous = RecordingStudioViews.configuration.store_ip
    RecordingStudioViews.configuration.store_ip = true
    sign_in @user
    get page_path(@page)
    context = page_context
    ipv4_id = SecureRandom.uuid
    post_ingest(
      context,
      event_id: ipv4_id,
      user_agent: "Mozilla/5.0 #{'X' * 2_000}",
      extra_headers: { "REMOTE_ADDR" => "1.2.3.4" },
      drain: false
    )
    refute_includes enqueued_jobs.to_s, "1.2.3.4"
    assert_includes enqueued_jobs.to_s, "1.2.3.0"
    perform_enqueued_jobs(only: RecordingStudioViews::WriteViewJob)
    ipv4 = RecordingStudioViews::ViewLog.find(ipv4_id)
    assert_equal "1.2.3.0", ipv4.ip
    assert_equal RecordingStudioViews::Configuration::USER_AGENT_LIMIT, ipv4.user_agent.length
    assert_equal "Mozilla/5.0 #{'X' * (RecordingStudioViews::Configuration::USER_AGENT_LIMIT - 'Mozilla/5.0 '.length)}",
                 ipv4.user_agent

    ipv6_id = SecureRandom.uuid
    post_ingest(
      context,
      event_id: ipv6_id,
      extra_headers: { "REMOTE_ADDR" => "2001:db8:85a3:8d3:1319:8a2e:370:7344" }
    )
    assert_equal "2001:db8:85a3::", RecordingStudioViews::ViewLog.find(ipv6_id).ip
  ensure
    RecordingStudioViews.configuration.store_ip = previous
  end

  test "store_ip default writes no ip and still saves user agent" do
    previous = RecordingStudioViews.configuration.store_ip
    RecordingStudioViews.configuration.store_ip = RecordingStudioViews::Configuration.new.store_ip
    sign_in @user
    get page_path(@page)
    event_id = SecureRandom.uuid
    post_ingest(
      page_context,
      event_id: event_id,
      user_agent: "TestAgent/1.0",
      extra_headers: { "REMOTE_ADDR" => "9.8.7.6" },
      drain: false
    )
    refute_includes enqueued_jobs.to_s, "9.8.7.6"
    perform_enqueued_jobs(only: RecordingStudioViews::WriteViewJob)
    view = RecordingStudioViews::ViewLog.find(event_id)
    assert_equal false, RecordingStudioViews.configuration.store_ip
    assert_nil view.ip
    assert_equal "TestAgent/1.0", view.user_agent
  ensure
    RecordingStudioViews.configuration.store_ip = previous
  end

  test "collector stores device and local geo without the full ip" do
    previous = RecordingStudioViews.configuration.store_ip
    previous_path = RecordingStudioViews.configuration.geoip_database_path
    RecordingStudioViews.configuration.store_ip = true
    RecordingStudioViews.configuration.geoip_database_path =
      RecordingStudioViews::Engine.root.join("test/fixtures/GeoIP2-City-Test.mmdb")
    RecordingStudioViews::GeoLookup.reset!
    chrome = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 " \
             "(KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
    sign_in @user
    get page_path(@page)
    event_id = SecureRandom.uuid
    post_ingest(
      page_context,
      event_id: event_id,
      user_agent: chrome,
      extra_headers: { "REMOTE_ADDR" => "81.2.69.142" }
    )
    view = RecordingStudioViews::ViewLog.find(event_id)
    assert_equal "81.2.69.0", view.ip
    assert_equal "Chrome", view.browser
    assert_equal "Windows", view.os
    assert_equal "10", view.os_version
    assert_equal "desktop", view.device_type
    assert_equal "United Kingdom", view.country
    assert_equal "England", view.region
    assert_equal "London", view.city
    assert_in_delta 51.5142, view.latitude, 0.0001
    assert_in_delta(-0.0931, view.longitude, 0.0001)
    assert_equal 0, RecordingStudioViews::ViewLog.where(ip: "81.2.69.142").count
  ensure
    RecordingStudioViews.configuration.store_ip = previous
    RecordingStudioViews.configuration.geoip_database_path = previous_path
    RecordingStudioViews::GeoLookup.reset!
  end

  test "geo off stores nil geo fields" do
    previous = RecordingStudioViews.configuration.store_ip
    RecordingStudioViews.configuration.store_ip = true
    RecordingStudioViews.configuration.geoip_database_path = nil
    RecordingStudioViews::GeoLookup.reset!
    sign_in @user
    get page_path(@page)
    event_id = SecureRandom.uuid
    post_ingest(page_context, event_id: event_id, extra_headers: { "REMOTE_ADDR" => "81.2.69.142" })
    view = RecordingStudioViews::ViewLog.find(event_id)
    assert_equal "81.2.69.0", view.ip
    assert_nil view.country
    assert_nil view.city
    assert_nil view.latitude
  ensure
    RecordingStudioViews.configuration.store_ip = previous
  end

  test "collector stores utm fields and keeps path without query" do
    sign_in @user
    get page_path(@page)
    event_id = SecureRandom.uuid
    post_ingest(
      page_context,
      event_id: event_id,
      extra_params: {
        path: "#{page_path(@page)}?utm_source=from-path&other=1",
        utm_source: " google ",
        utm_medium: "cpc",
        utm_term: "kits",
        utm_content: "hero",
        utm_campaign: "spring"
      }
    )
    view = RecordingStudioViews::ViewLog.find(event_id)
    assert_equal page_path(@page), view.path
    refute_includes view.path, "?"
    assert_equal "google", view.utm_source
    assert_equal "cpc", view.utm_medium
    assert_equal "kits", view.utm_term
    assert_equal "hero", view.utm_content
    assert_equal "spring", view.utm_campaign
  end

  test "disabled types skipped pages consent bots and policy denials create no views" do
    sign_in @user
    get folder_path(@folder)
    assert_equal false, page_context["dispatch"]
    assert_no_difference -> { RecordingStudioViews::ViewLog.count } do
      ingest_from_last_page
    end

    get skipped_page_path
    assert_response :success
    assert_equal false, page_context.fetch("dispatch")

    get no_consent_page_path(@page)
    assert_equal false, page_context["dispatch"]

    get public_page_path(@page), headers: { "HTTP_USER_AGENT" => "Googlebot/2.1" }
    context = page_context
    post_ingest(context, event_id: SecureRandom.uuid, user_agent: "Googlebot/2.1")
    assert_equal 0, RecordingStudioViews::ViewLog.count
  end

  test "the same event uuid inserts one row including concurrent posts" do
    sign_in @user
    get page_path(@page)
    context = page_context
    event_id = SecureRandom.uuid

    assert_difference -> { RecordingStudioViews::ViewLog.count }, 1 do
      2.times { post_ingest(context, event_id: event_id) }
    end
    assert_equal 1, RecordingStudioViews::ViewReceipt.where(id: event_id).count

    threads = Array.new(2) do
      Thread.new do
        post_ingest(page_context_from(context), event_id: event_id)
      end
    end
    threads.each(&:join)
    assert_equal 1, RecordingStudioViews::ViewLog.where(id: event_id).count
    assert_equal 1, RecordingStudioViews::ViewReceipt.where(id: event_id).count
  end

  test "forged tokens and target ids cannot cross roots" do
    sign_in @user
    get page_path(@page)
    context = page_context
    forged = RecordingStudioViews::PageContext.new(
      kind: :recording,
      recording_id: @page_recording.id,
      root_recording_id: @client_root.id,
      resource_type: "Page",
      page_key: "recording",
      version: 1
    )
    token = RecordingStudioViews::ContextToken.issue(forged)
    post_ingest(context.merge("token" => token), event_id: SecureRandom.uuid)
    assert_equal 0, RecordingStudioViews::ViewLog.count

    post_ingest({ "token" => "not-a-token" }, event_id: SecureRandom.uuid)
    assert_response :forbidden
    assert_equal 0, RecordingStudioViews::ViewLog.count
  end

  test "anonymous public tracking works and private tracking fails closed" do
    manager = password_user("views-publisher@example.com")
    publish_page!(@page, manager, @studio)

    get public_page_path(@page)
    assert_response :success
    view = nil
    assert_difference -> { RecordingStudioViews::ViewLog.count }, 1 do
      view = ingest_from_last_page
    end
    assert_nil view.actor_id
    assert_nil view.actor_type

    get page_path(@page)
    assert_includes [301, 302, 401], response.status
  end

  test "accessible allowed denied anonymous public and revoked access" do
    outsider = password_user("views-denied@example.com")
    sign_in outsider
    get page_path(@page)
    assert_response :forbidden
    refute page_context["dispatch"]

    sign_in @user
    get page_path(@page)
    assert_response :success
    assert_difference -> { RecordingStudioViews::ViewLog.count }, 1 do
      ingest_from_last_page
    end

    manager = password_user("views-manager@example.com")
    allow_admin!(manager, @studio)
    revoke_view!(@user, @studio, manager: manager)
    get page_path(@page)
    assert_response :forbidden
  end

  test "revising a page keeps the recording id" do
    sign_in @user
    recording_id = @page_recording.id
    Current.actor = @user
    @page_recording.revise(@page_recording) { |recordable| recordable.title = "Getting Started revised" }
    current_page = RecordingStudio::Recording.find(recording_id).recordable
    get page_path(current_page)
    view = ingest_from_last_page
    assert_equal recording_id, view.recording_id
  end

  test "rebuilding a daily summary twice does not double counts and stays root scoped" do
    sign_in @user
    get page_path(@page)
    ingest_from_last_page
    switch_root(@client_root)
    get page_path(@client_page)
    assert_response :success
    ingest_from_last_page
    assert_response :no_content

    day = Time.now.utc.to_date
    RecordingStudioLogs.aggregate_day!(day)
    first = RecordingStudioViews::DailyViewSummary.where(root_recording_id: @studio_root.id).sum(:views)
    RecordingStudioLogs.aggregate_day!(day)
    second = RecordingStudioViews::DailyViewSummary.where(root_recording_id: @studio_root.id).sum(:views)
    assert_equal first, second
    other = RecordingStudioViews::DailyViewSummary.where(root_recording_id: @client_root.id).sum(:views)
    refute_equal 0, other
    studio_ids = RecordingStudioViews::DailyViewSummary.where(root_recording_id: @studio_root.id).pluck(:recording_id)
    refute_includes studio_ids, @client_page_recording.id
  end

  test "schema is ordinary and receipts roll back with failed inserts" do
    inspection = RecordingStudioLogs::Schema.inspect_table("recording_studio_views_view_logs")
    refute inspection.partitioned
    log = RecordingStudioLogs.logs.find { |item| item.model_name == "RecordingStudioViews::ViewLog" }
    assert_nil log.partition_interval

    context = RecordingStudioViews::PageContext.new(
      kind: :site,
      recording_id: nil,
      root_recording_id: nil,
      resource_type: "Site",
      page_key: "site.about",
      version: 1
    )
    event_id = SecureRandom.uuid
    original = RecordingStudioViews::ViewLog.method(:insert_all!)
    RecordingStudioViews::ViewLog.define_singleton_method(:insert_all!) do |*_args, **_kwargs|
      raise ActiveRecord::StatementInvalid, "disk full"
    end

    result = RecordingStudioViews::WriteView.call(
      event_id: event_id,
      context: context,
      path: "/site/about"
    )

    assert result.failure?
    assert_nil RecordingStudioViews::ViewReceipt.find_by(id: event_id)
  ensure
    RecordingStudioViews::ViewLog.define_singleton_method(:insert_all!) do |*args, **kwargs, &block|
      original.call(*args, **kwargs, &block)
    end
  end

  test "conflicting event id reuse keeps the first view" do
    sign_in @user
    get page_path(@page)
    context = page_context
    event_id = SecureRandom.uuid
    post_ingest(context, event_id: event_id)
    assert_response :no_content
    get workspace_search_path(@studio)
    assert_response :success
    other = page_context
    assert other["dispatch"]
    first_path = RecordingStudioViews::ViewLog.find(event_id).path
    post_ingest(other, event_id: event_id)
    assert_response :no_content
    assert_equal 1, RecordingStudioViews::ViewLog.where(id: event_id).count
    assert_equal 1, RecordingStudioViews::ViewReceipt.where(id: event_id).count
    assert_equal first_path, RecordingStudioViews::ViewLog.find(event_id).path
  end

  test "site pages are recorded only when enabled" do
    get site_about_path
    view = nil
    assert_difference -> { RecordingStudioViews::ViewLog.count }, 1 do
      view = ingest_from_last_page
    end
    assert_nil view.root_recording_id
    assert_equal "site.about", view.page_key
  end

  test "sign in sign up and home have site page keys and unidentified pages stay skipped" do
    get new_user_session_path
    assert_response :success
    assert_equal "site.sign_in", ingest_from_last_page.page_key

    get new_user_registration_path
    assert_response :success
    assert_equal "site.sign_up", ingest_from_last_page.page_key

    get root_path
    assert_response :success
    assert_equal "site.home", ingest_from_last_page.page_key

    sign_in @user
    get docs_install_path
    assert_response :success
    assert_includes response.body, "flat-pack-page-nav"
    assert_includes response.body, 'href="/"'
    assert_equal false, page_context["dispatch"]
  end

  test "a tracking error leaves the html page usable" do
    sign_in @user
    previous = RecordingStudioViews.configuration.recording_resolver
    RecordingStudioViews.configuration.recording_resolver = lambda { |*|
      raise "resolver exploded"
    }

    get page_path(@page)
    assert_response :success
    assert_includes response.body, "Getting Started"
    assert_equal false, page_context["dispatch"]
  ensure
    RecordingStudioViews.configuration.recording_resolver = previous
  end

  test "error pages do not count" do
    get error_not_found_path
    assert_response :not_found
    assert_equal false, page_context["dispatch"]

    get error_crash_path
    assert_response :internal_server_error
    assert_equal false, page_context["dispatch"]
  end

  test "ingestion rejects a missing origin" do
    sign_in @user
    get page_path(@page)
    context = page_context
    post "/recording_studio_views/views",
         params: { event_id: SecureRandom.uuid, token: context["token"], path: page_path(@page) },
         as: :json,
         headers: { "CONTENT_TYPE" => "application/json", "HTTP_X_CSRF_TOKEN" => csrf_token }
    restore_main_app
    assert_response :forbidden
    assert_equal 0, RecordingStudioViews::ViewLog.count
  end

  test "collector honors the configured rate limit window" do
    with_rate_limits(visitor: 1, visitor_root: 100, window: 2.seconds) do
      sign_in @user
      get page_path(@page)
      context = page_context
      freeze_time do
        post_ingest(context, event_id: SecureRandom.uuid, extra_headers: { "REMOTE_ADDR" => "9.8.7.6" })
        assert_response :no_content

        post_ingest(context, event_id: SecureRandom.uuid, extra_headers: { "REMOTE_ADDR" => "9.8.7.6" })
        assert_response :too_many_requests
        assert_equal "2", response.headers["Retry-After"]

        travel 3.seconds
        post_ingest(context, event_id: SecureRandom.uuid, extra_headers: { "REMOTE_ADDR" => "9.8.7.6" })
        assert_response :no_content
      end
    end
  end

  test "throttled collector post returns 429 with retry after and writes nothing" do
    with_rate_limits(visitor: 1, visitor_root: 100) do |store|
      sign_in @user
      get page_path(@page)
      context = page_context
      events = []
      subscriber = ActiveSupport::Notifications.subscribe(RecordingStudioViews::Instrumentation::EVENT) do |*args|
        events << ActiveSupport::Notifications::Event.new(*args)
      end
      post_ingest(context, event_id: SecureRandom.uuid, extra_headers: { "REMOTE_ADDR" => "1.2.3.4" })
      assert_response :no_content
      assert_equal 1, RecordingStudioViews::ViewLog.count

      post_ingest(context, event_id: SecureRandom.uuid, extra_headers: { "REMOTE_ADDR" => "1.2.3.4" })
      assert_response :too_many_requests
      assert_equal "60", response.headers["Retry-After"]
      assert_equal 1, RecordingStudioViews::ViewLog.count
      assert_equal 1, RecordingStudioViews::ViewReceipt.count
      assert events.any? { |event| event.payload[:reason] == "throttled" }
      keys = store.instance_variable_get(:@data).keys.join
      refute_includes keys, "1.2.3.4"
      assert_includes keys, Digest::SHA256.hexdigest("1.2.3.0")
    ensure
      ActiveSupport::Notifications.unsubscribe(subscriber) if subscriber
    end
  end

  test "raising rate limit store returns 429 when fail closed" do
    store = Object.new
    store.define_singleton_method(:increment) { |*| raise "cache down" }
    previous_store = RecordingStudioViews.configuration.rate_limit_store
    previous_fail_closed = RecordingStudioViews.configuration.rate_limit_fail_closed
    RecordingStudioViews.configuration.rate_limit_store = store
    RecordingStudioViews.configuration.rate_limit_fail_closed = true
    events = []
    subscriber = ActiveSupport::Notifications.subscribe(RecordingStudioViews::Instrumentation::EVENT) do |*args|
      events << ActiveSupport::Notifications::Event.new(*args)
    end
    sign_in @user
    get page_path(@page)
    assert_no_difference -> { RecordingStudioViews::ViewLog.count } do
      post_ingest(page_context, event_id: SecureRandom.uuid)
    end
    assert_response :too_many_requests
    assert events.any? { |event| event.payload[:reason] == "rate_limit_store" }
    assert events.any? { |event| event.payload[:reason] == "throttled" }
  ensure
    RecordingStudioViews.configuration.rate_limit_store = previous_store
    RecordingStudioViews.configuration.rate_limit_fail_closed = previous_fail_closed
    ActiveSupport::Notifications.unsubscribe(subscriber) if subscriber
  end

  test "raising rate limit store records the view when fail closed is off" do
    store = Object.new
    store.define_singleton_method(:increment) { |*| raise "cache down" }
    previous_store = RecordingStudioViews.configuration.rate_limit_store
    previous_fail_closed = RecordingStudioViews.configuration.rate_limit_fail_closed
    RecordingStudioViews.configuration.rate_limit_store = store
    RecordingStudioViews.configuration.rate_limit_fail_closed = false
    events = []
    subscriber = ActiveSupport::Notifications.subscribe(RecordingStudioViews::Instrumentation::EVENT) do |*args|
      events << ActiveSupport::Notifications::Event.new(*args)
    end
    sign_in @user
    get page_path(@page)
    assert_difference -> { RecordingStudioViews::ViewLog.count }, 1 do
      post_ingest(page_context, event_id: SecureRandom.uuid)
    end
    assert_response :no_content
    assert events.any? { |event| event.payload[:reason] == "rate_limit_store" }
  ensure
    RecordingStudioViews.configuration.rate_limit_store = previous_store
    RecordingStudioViews.configuration.rate_limit_fail_closed = previous_fail_closed
    ActiveSupport::Notifications.unsubscribe(subscriber) if subscriber
  end

  test "host page render never touches the collector rate limiter" do
    store = Object.new
    called = false
    store.define_singleton_method(:increment) do |*|
      called = true
      raise "limiter should not run"
    end
    previous = RecordingStudioViews.configuration.rate_limit_store
    RecordingStudioViews.configuration.rate_limit_store = store
    sign_in @user
    get page_path(@page)
    assert_response :success
    refute called
    assert page_context["dispatch"]
  ensure
    RecordingStudioViews.configuration.rate_limit_store = previous
  end

  test "guest collector post with an empty csrf token returns 204 and enqueues the write" do
    get root_path
    assert_response :success
    context = page_context
    assert context["dispatch"]
    assert context["token"].present?
    event_id = SecureRandom.uuid
    events = []
    subscriber = subscribe_ingestion(events)

    with_forgery_protection do
      assert_enqueued_with(job: RecordingStudioViews::WriteViewJob, queue: "default") do
        post_collector(token: context["token"], event_id: event_id, path: "/")
      end
      assert_response :no_content
      assert_equal 0, RecordingStudioViews::ViewLog.count
      assert_equal 0, RecordingStudioViews::ViewReceipt.count
      refute events.any? { |event| event.payload[:reason] == "csrf" }

      perform_enqueued_jobs(only: RecordingStudioViews::WriteViewJob)
      view = RecordingStudioViews::ViewLog.find(event_id)
      assert_nil view.actor_id
      assert_nil view.actor_type
      assert_equal "site.home", view.page_key
    end
  ensure
    ActiveSupport::Notifications.unsubscribe(subscriber) if subscriber
  end

  test "cross origin collector post returns 403 and enqueues nothing" do
    get root_path
    context = page_context
    events = []
    subscriber = subscribe_ingestion(events)

    with_forgery_protection do
      assert_no_enqueued_jobs only: RecordingStudioViews::WriteViewJob do
        post_collector(token: context["token"], headers: { "HTTP_ORIGIN" => "https://evil.example" })
      end
      assert_response :forbidden
      assert_equal 0, RecordingStudioViews::ViewLog.count
      assert events.any? { |event| event.payload[:reason] == "origin" }
      refute events.any? { |event| event.payload[:reason] == "csrf" }
    end
  ensure
    ActiveSupport::Notifications.unsubscribe(subscriber) if subscriber
  end

  test "sec fetch site other than same-origin returns 403 and enqueues nothing" do
    get root_path
    context = page_context
    events = []
    subscriber = subscribe_ingestion(events)

    with_forgery_protection do
      assert_no_enqueued_jobs only: RecordingStudioViews::WriteViewJob do
        post_collector(token: context["token"], headers: { "HTTP_SEC_FETCH_SITE" => "cross-site" })
      end
      assert_response :forbidden
      assert_equal 0, RecordingStudioViews::ViewLog.count
      assert events.any? { |event| event.payload[:reason] == "fetch_site" }
    end
  ensure
    ActiveSupport::Notifications.unsubscribe(subscriber) if subscriber
  end

  test "bad or expired page tokens and non-json posts are rejected" do
    get root_path
    context = page_context
    events = []
    subscriber = subscribe_ingestion(events)

    with_forgery_protection do
      assert_no_enqueued_jobs only: RecordingStudioViews::WriteViewJob do
        post_ingest({ "token" => "not-a-token" }, event_id: SecureRandom.uuid, drain: false)
      end
      assert_response :forbidden
      assert events.any? { |event| event.payload[:reason] == "invalid_token" }

      events.clear
      travel 3.hours do
        assert_no_enqueued_jobs only: RecordingStudioViews::WriteViewJob do
          post_ingest(context, event_id: SecureRandom.uuid, drain: false)
        end
        assert_response :forbidden
      end
      assert events.any? { |event| event.payload[:reason] == "invalid_token" }

      events.clear
      assert_no_enqueued_jobs only: RecordingStudioViews::WriteViewJob do
        post "/recording_studio_views/views",
             params: { event_id: SecureRandom.uuid, token: context["token"], path: "/" }.to_json,
             headers: { "CONTENT_TYPE" => "text/plain", "HTTP_ORIGIN" => origin_url, "HTTP_X_CSRF_TOKEN" => "" }
      end
      restore_main_app
      assert_response :forbidden
      assert events.any? { |event| event.payload[:reason] == "content_type" }
      assert_equal 0, RecordingStudioViews::ViewLog.count
      assert_equal 0, RecordingStudioViews::ViewReceipt.count
    end
  ensure
    ActiveSupport::Notifications.unsubscribe(subscriber) if subscriber
  end

  test "ownership recheck at ingest excludes a denied root" do
    sign_in @user
    get page_path(@page)
    context = page_context
    previous = RecordingStudioViews.configuration.root_ownership_policy
    RecordingStudioViews.configuration.root_ownership_policy = ->(*) { false }
    post_ingest(context, event_id: SecureRandom.uuid)
    assert_response :no_content
    assert_equal 0, RecordingStudioViews::ViewLog.count
  ensure
    RecordingStudioViews.configuration.root_ownership_policy = previous
  end

  test "shared root ownership skips a recording from another root" do
    sign_in @user
    previous = RecordingStudioViews.configuration.root_ownership_policy
    RecordingStudioViews.configuration.root_ownership_policy = lambda { |_controller, root|
      root.id.to_s == @studio_root.id.to_s
    }

    get page_path(@client_page)
    assert_response :success
    assert_equal false, page_context["dispatch"]
  ensure
    RecordingStudioViews.configuration.root_ownership_policy = previous
  end

  test "delete_for_root removes that root's views and site cleanup skips unaggregated rows" do
    sign_in @user
    get page_path(@page)
    ingest_from_last_page
    get site_about_path
    ingest_from_last_page
    get site_about_path
    ingest_from_last_page

    studio_count = RecordingStudioViews::ViewLog.where(root_recording_id: @studio_root.id).count
    site_count = RecordingStudioViews::ViewLog.where(root_recording_id: nil).count
    assert_equal 1, studio_count
    assert_equal 2, site_count

    RecordingStudioViews.delete_for_root(root_recording_id: @studio_root.id)
    assert_equal 0, RecordingStudioViews::ViewLog.where(root_recording_id: @studio_root.id).count
    assert_equal site_count, RecordingStudioViews::ViewLog.where(root_recording_id: nil).count

    RecordingStudioViews::SiteCleanup.call(before: Time.current.utc + 1.second)
    assert_equal site_count, RecordingStudioViews::ViewLog.where(root_recording_id: nil).count

    RecordingStudioLogs.aggregate_day!(Time.now.utc.to_date)
    RecordingStudioViews::SiteCleanup.call(before: Time.current.utc + 1.second)
    assert_equal 0, RecordingStudioViews::ViewLog.where(root_recording_id: nil).count
  end

  private

  def switch_root(root_recording)
    patch "/recording_studio_root_switchable/v1/root_switch", params: {
      scope: "all_workspaces",
      root_switch: {
        root_recording_id: root_recording.id,
        return_to: "/"
      }
    }
  ensure
    restore_main_app
  end

  def find_or_record(recordable, root, parent)
    RecordingStudio::Recording.find_by(recordable_type: recordable.class.name, recordable_id: recordable.id) ||
      RecordingStudio.record!(
        action: "created",
        recordable: recordable,
        root_recording: root,
        parent_recording: parent
      ).recording
  end

  def page_context
    script = css_select("script[data-recording-studio-views-context]").first
    return {} unless script

    JSON.parse(script.text)
  end

  def page_context_from(context)
    context
  end

  def ingest_from_last_page
    event_id = SecureRandom.uuid
    post_ingest(page_context, event_id: event_id)
    RecordingStudioViews::ViewLog.find_by(id: event_id)
  end

  def post_ingest(context, event_id:, user_agent: "Mozilla/5.0 Chrome/120.0", extra_headers: {}, extra_params: {},
                  drain: true)
    post "/recording_studio_views/views",
         params: { event_id: event_id, token: context["token"], path: context_path }.merge(extra_params),
         as: :json,
         headers: ingest_headers.merge("HTTP_USER_AGENT" => user_agent).merge(extra_headers)
  ensure
    restore_main_app
    perform_enqueued_jobs(only: RecordingStudioViews::WriteViewJob) if drain
  end

  def post_collector(token:, event_id: SecureRandom.uuid, path: "/", headers: {})
    post "/recording_studio_views/views",
         params: { event_id: event_id, token: token, path: path },
         as: :json,
         headers: {
           "CONTENT_TYPE" => "application/json",
           "HTTP_ORIGIN" => origin_url,
           "HTTP_SEC_FETCH_SITE" => "same-origin",
           "HTTP_X_CSRF_TOKEN" => ""
         }.merge(headers)
  ensure
    restore_main_app
  end

  def subscribe_ingestion(events)
    ActiveSupport::Notifications.subscribe(RecordingStudioViews::Instrumentation::EVENT) do |*args|
      events << ActiveSupport::Notifications::Event.new(*args)
    end
  end

  def with_forgery_protection
    previous = RecordingStudioViews::ApplicationController.allow_forgery_protection
    RecordingStudioViews::ApplicationController.allow_forgery_protection = true
    yield
  ensure
    RecordingStudioViews::ApplicationController.allow_forgery_protection = previous
  end

  def restore_main_app
    session = integration_session
    session.instance_variable_set(:@app, Rails.application)
    session.instance_variable_set(:@controller, nil)
    session.instance_variable_set(:@url_options, nil)
  end

  def context_path
    path = request.path
    path.presence || "/"
  end

  def ingest_headers
    {
      "CONTENT_TYPE" => "application/json",
      "HTTP_ORIGIN" => origin_url,
      "HTTP_X_CSRF_TOKEN" => csrf_token
    }
  end

  def origin_url
    "http://www.example.com"
  end

  def csrf_token
    meta = css_select('meta[name="csrf-token"]').first
    meta ? meta["content"] : ""
  end

  def with_rate_limits(visitor:, visitor_root:, window: nil)
    previous = {
      store: RecordingStudioViews.configuration.rate_limit_store,
      visitor: RecordingStudioViews.configuration.visitor_rate_limit,
      visitor_root: RecordingStudioViews.configuration.visitor_root_rate_limit,
      window: RecordingStudioViews.configuration.rate_limit_window
    }
    store = ActiveSupport::Cache::MemoryStore.new
    RecordingStudioViews.configuration.rate_limit_store = store
    RecordingStudioViews.configuration.visitor_rate_limit = visitor
    RecordingStudioViews.configuration.visitor_root_rate_limit = visitor_root
    RecordingStudioViews.configuration.rate_limit_window = window if window
    yield store
  ensure
    RecordingStudioViews.configuration.rate_limit_store = previous[:store]
    RecordingStudioViews.configuration.visitor_rate_limit = previous[:visitor]
    RecordingStudioViews.configuration.visitor_root_rate_limit = previous[:visitor_root]
    RecordingStudioViews.configuration.rate_limit_window = previous[:window]
  end
end
