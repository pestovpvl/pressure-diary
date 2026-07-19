class ApplicationMailer < ActionMailer::Base
  default from: ENV.fetch("MAILER_FROM", "no-reply@pressure-diary.local")
  layout "mailer"
end
