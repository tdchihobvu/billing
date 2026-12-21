# The ZIMRA fiscal day on the RevMax device: its state, opening and closing it, and a record of each.
class FiscalDaysController < ApplicationController
  def index
    @events = FiscalDayEvent.recent.includes(:user).limit(30)
    @last_opened = FiscalDayEvent.last_opened
    client = RevmaxClient.new
    begin
      @status = client.status
      @max_hours = client.config.dig("Data", "taxPayerDayMaxHrs")
    rescue RevmaxClient::Error, *RevmaxClient::NETWORK_ERRORS => e
      @device_error = e.message
    end
  end

  def open_day
    perform("open")
  end

  def close_day
    perform("close")
  end

  private

  def perform(action)
    event = FiscalDayEvent.perform(action, user: current_user)
    flash_key = event.success ? :notice : :alert
    verb = action == "open" ? "opened" : "closed"
    message = event.success ? "Fiscal day #{event.fiscal_day_no} #{verb}." : "ZIMRA refused: #{event.message}"
    redirect_to fiscal_days_path, flash_key => message, status: :see_other
  end
end
