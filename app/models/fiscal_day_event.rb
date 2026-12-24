
# One open or close of the ZIMRA fiscal day on the RevMax device,
# kept so every day is on record:
# who did it (nil user = the scheduled task), when, the day number
# and what RevMax answered.
class FiscalDayEvent < ApplicationRecord
  ACTIONS = %w[open close].freeze

  belongs_to :user, optional: true

  validates :action, inclusion: { in: ACTIONS }

  scope :recent, -> { order(created_at: :desc) }

  # Opens or closes the day and records the outcome, failed or not.
  # Returns the event.
  def self.perform(action, user: nil, client: RevmaxClient.new)
    unless ACTIONS.include?(action)
      raise ArgumentError, "unknown fiscal day action #{action}"
    end

    res = nil

    begin
      res = action == "open" ? client.open_day : client.close_day
      success = true
      message = res["Message"]
    rescue RevmaxClient::Error, *RevmaxClient::NETWORK_ERRORS => e
      success = false
      message = e.message
    end

    day_no = res&.dig("Data", "fiscalDayNo")

    if day_no.nil?
      begin
        day_no = client.status["lastFiscalDayNo"]
      rescue RevmaxClient::Error, *RevmaxClient::NETWORK_ERRORS
        day_no = nil
      end
    end

    create!(
      action: action,
      success: success,
      message: message.to_s.truncate(250),
      fiscal_day_no: day_no&.to_s,
      user_id: user&.id,
      tenant_id: user&.tenant_id
    )
  end

  # The last successful open, if the day was opened through this app.
  def self.last_opened
    where(action: "open", success: true).recent.first
  end

  def by
    user&.fullname || "Scheduled task"
  end
end
