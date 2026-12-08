# frozen_string_literal: true

module RecordingStudioViews
  # Inserts one accepted beacon. The receipt primary key makes a retry store one row.
  class WriteViewJob < ActiveJob::Base
    class StorageFailure < StandardError; end

    queue_as :default

    # Sidekiq on the host retries 0 times. Active Job enqueues the next attempt.
    retry_on StorageFailure, wait: :polynomially_longer, attempts: 5

    def self.payload_for(write, occurred_at: Time.current.utc)
      actor = write[:actor]
      {
        event_id: write[:event_id],
        context: write[:context].token_payload,
        path: write[:path],
        actor_type: actor_label(actor),
        actor_id: actor_identifier(actor),
        visitor_token_digest: write[:visitor_token_digest],
        captured: serializable_capture(write[:captured]),
        occurred_at: occurred_at
      }
    end

    def self.actor_label(actor)
      return if actor.nil?

      actor.class.name.to_s[0, Configuration::ACTOR_TYPE_LIMIT]
    end

    def self.actor_identifier(actor)
      return if actor.nil? || !actor.respond_to?(:id)

      actor.id.to_s[0, 64]
    end

    def self.serializable_capture(captured)
      fields = captured.to_h.symbolize_keys
      WriteView::CAPTURED_KEYS.index_with { |key| serializable_value(fields[key]) }
    end

    def self.serializable_value(value)
      case value
      when nil, String, Integer, Float, TrueClass, FalseClass
        value
      when Numeric
        value.to_f
      else
        value.to_s
      end
    end

    private_class_method :actor_label, :actor_identifier, :serializable_capture, :serializable_value

    def perform(view)
      result = WriteView.call(**write_kwargs(view))
      return if result.success?
      return unless result.errors.include?(:retryable)

      raise StorageFailure, result.error.presence || "view write failed"
    end

    private

    def write_kwargs(view)
      data = view.to_h.symbolize_keys
      {
        event_id: data[:event_id],
        context: page_context(data[:context]),
        path: data[:path],
        actor_identity: { type: data[:actor_type], id: data[:actor_id] },
        visitor_token_digest: data[:visitor_token_digest],
        captured: data[:captured] || {},
        occurred_at: data[:occurred_at]
      }
    end

    def page_context(payload)
      data = payload.to_h.symbolize_keys
      PageContext.new(
        kind: data.fetch(:kind).to_sym,
        recording_id: data[:recording_id],
        root_recording_id: data[:root_recording_id],
        resource_type: data[:resource_type],
        page_key: data[:page_key],
        version: data[:version]
      )
    end
  end
end
