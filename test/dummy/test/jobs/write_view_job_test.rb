# frozen_string_literal: true

require "test_helper"
require "securerandom"

class WriteViewJobTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  test "the job writes the view and a second run does not duplicate it" do
    event_id = SecureRandom.uuid
    payload = job_payload(event_id, site_context, path: "/site/about")
    RecordingStudioViews::WriteViewJob.perform_now(payload)
    RecordingStudioViews::WriteViewJob.perform_now(payload)

    assert_equal 1, RecordingStudioViews::ViewLog.where(id: event_id).count
    assert_equal 1, RecordingStudioViews::ViewReceipt.where(id: event_id).count
    view = RecordingStudioViews::ViewLog.find(event_id)
    assert_equal "/site/about", view.path
    assert_equal "site.about", view.page_key
    assert_equal "User", view.actor_type
    assert_equal "actor-1", view.actor_id
  end

  test "a conflicting event id keeps the first view" do
    event_id = SecureRandom.uuid
    RecordingStudioViews::WriteViewJob.perform_now(job_payload(event_id, site_context("site.about"), path: "/about"))
    RecordingStudioViews::WriteViewJob.perform_now(job_payload(event_id, site_context("site.other"), path: "/other"))

    assert_equal 1, RecordingStudioViews::ViewLog.where(id: event_id).count
    assert_equal "/about", RecordingStudioViews::ViewLog.find(event_id).path
  end

  test "occurred_at is the enqueue time and arrived_at is the insert" do
    event_id = SecureRandom.uuid
    accepted = Time.utc(2026, 1, 2, 3, 4, 5)
    payload = job_payload(event_id, site_context).merge(occurred_at: accepted)

    travel_to(accepted + 2.hours) do
      RecordingStudioViews::WriteViewJob.perform_now(payload)
    end

    view = RecordingStudioViews::ViewLog.find(event_id)
    assert_in_delta accepted.to_f, view.occurred_at.to_f, 1
    assert_in_delta (accepted + 2.hours).to_f, view.arrived_at.to_f, 5
  end

  test "a storage failure leaves no receipt and the retry inserts the view" do
    event_id = SecureRandom.uuid
    payload = job_payload(event_id, site_context)
    original = RecordingStudioViews::ViewLog.method(:insert_all!)
    RecordingStudioViews::ViewLog.define_singleton_method(:insert_all!) do |*_args, **_kwargs|
      raise ActiveRecord::StatementInvalid, "disk full"
    end

    begin
      assert_enqueued_jobs 1, only: RecordingStudioViews::WriteViewJob do
        RecordingStudioViews::WriteViewJob.perform_now(payload)
      end
      assert_nil RecordingStudioViews::ViewReceipt.find_by(id: event_id)
    ensure
      RecordingStudioViews::ViewLog.define_singleton_method(:insert_all!) do |*args, **kwargs, &block|
        original.call(*args, **kwargs, &block)
      end
    end

    perform_enqueued_jobs(only: RecordingStudioViews::WriteViewJob, at: 1.hour.from_now)
    assert_equal 1, RecordingStudioViews::ViewLog.where(id: event_id).count
  end

  private

  def site_context(page_key = "site.about")
    RecordingStudioViews::PageContext.new(
      kind: :site,
      recording_id: nil,
      root_recording_id: nil,
      resource_type: "Site",
      page_key: page_key,
      version: 1
    )
  end

  def job_payload(event_id, context, path: "/site/about")
    RecordingStudioViews::WriteViewJob.payload_for(
      {
        event_id: event_id,
        context: context,
        path: path,
        actor: nil,
        visitor_token_digest: nil,
        captured: { user_agent: "Agent/1" }
      }
    ).merge(actor_type: "User", actor_id: "actor-1")
  end
end
