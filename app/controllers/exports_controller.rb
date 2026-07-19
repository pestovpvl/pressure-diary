class ExportsController < ApplicationController
  def readings
    response.headers["Cache-Control"] = "no-store"
    send_data ReadingsCsvExporter.call(user: Current.user),
      filename: "pressure-diary-readings-#{Time.zone.today.iso8601}.csv",
      type: "text/csv; charset=utf-8",
      disposition: "attachment"
  end
end
