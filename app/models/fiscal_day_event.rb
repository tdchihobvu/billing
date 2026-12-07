# One open or close of the ZIMRA fiscal day on the RevMax device, kept so every day is on record:
# who did it (nil user = the scheduled task), when, the day number and what RevMax answered.
class FiscalDayEvent < ApplicationRecord
  ACTIONS = %w[open close].freeze

  belongs_to :user, optional: true

  validates :action, inclusion: { in: ACTIONS }

  scope :recent, -> { order(created_at: :desc) }

  # Opens or closes the day and records the outcome, failed or not. Returns the event.
  def self.perform(action, user: nil, client: RevmaxClient.new)
    raise ArgumentError, "unknown fiscal day action #{action}" unless ACTIONS.include?(action)

    begin
      res = action == "open" ? client.open_day : client.close_day
      success, message = true, res["Message"]
    rescue RevmaxClient::Error, *RevmaxClient::NETWORK_ERRORS => e
      success, message = false, e.message
    end
    day_no = res&.dig("Data", "fiscalDayNo") || (client.status["lastFiscalDayNo"] rescue nil)

    create!(action: action, success: success, message: message.to_s.truncate(250), fiscal_day_no: day_no&.to_s,
            user_id: user&.id, tenant_id: user&.tenant_id)
  end

  # The last successful open, if the day was opened through this app.
  def self.last_opened = where(action: "open", success: true).recent.first

  def by = user&.fullname || "Scheduled task"
end
