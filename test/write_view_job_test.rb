# frozen_string_literal: true

require "test_helper"

class WriteViewJobTest < Minitest::Test
  class Actor
    def id
      "42"
    end
  end

  def test_queue_is_default
    assert_equal "default", RecordingStudioViews::WriteViewJob.new({}).queue_name
  end

  def test_payload_keeps_actor_and_masked_capture_fields
    context = RecordingStudioViews::PageContext.new(
      kind: :site,
      recording_id: nil,
      root_recording_id: nil,
      resource_type: "Site",
      page_key: "site.about",
      version: 1
    )
    actor = Actor.new
    payload = RecordingStudioViews::WriteViewJob.payload_for(
      {
        event_id: "11111111-1111-1111-1111-111111111111",
        context: context,
        path: "/site/about",
        actor: actor,
        visitor_token_digest: "digest",
        captured: { ip: "1.2.3.0", user_agent: "Agent", raw_ip: "1.2.3.4", country: "France" }
      }
    )

    assert_equal "11111111-1111-1111-1111-111111111111", payload[:event_id]
    assert_equal "site", payload[:context][:kind]
    assert_equal "site.about", payload[:context][:page_key]
    assert_equal actor.class.name, payload[:actor_type]
    assert_equal "42", payload[:actor_id]
    assert_equal "digest", payload[:visitor_token_digest]
    assert_equal "1.2.3.0", payload[:captured][:ip]
    assert_equal "France", payload[:captured][:country]
    assert_nil payload[:captured][:raw_ip]
    refute_includes payload.inspect, "1.2.3.4"
    assert_kind_of Time, payload[:occurred_at]
  end

  def test_payload_allows_a_blank_actor
    context = RecordingStudioViews::PageContext.skipped
    payload = RecordingStudioViews::WriteViewJob.payload_for(
      {
        event_id: "11111111-1111-1111-1111-111111111111",
        context: context,
        path: "/",
        actor: nil,
        visitor_token_digest: nil,
        captured: {}
      }
    )

    assert_nil payload[:actor_type]
    assert_nil payload[:actor_id]
  end

  def test_forgery_protection_is_skipped_only_for_create
    root = File.expand_path("..", __dir__)
    base = File.read(File.join(root, "app/controllers/recording_studio_views/application_controller.rb"))
    ingest = File.read(File.join(root, "app/controllers/recording_studio_views/ingestions_controller.rb"))

    assert_includes base, "protect_from_forgery with: :exception"
    assert_includes base, "rescue_from ActionController::InvalidAuthenticityToken"
    refute_includes base, "skip_forgery_protection"
    assert_includes ingest, "skip_forgery_protection only: :create"
    refute_includes ingest, "protect_from_forgery"
  end
end
