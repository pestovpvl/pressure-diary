document.addEventListener("DOMContentLoaded", () => {
  const timezoneField = document.querySelector("[data-browser-timezone]")

  if (timezoneField) {
    const browserTimezone = Intl.DateTimeFormat().resolvedOptions().timeZone

    if (browserTimezone) timezoneField.value = browserTimezone
  }

  document.querySelectorAll("[data-auto-submit]").forEach((field) => {
    field.addEventListener("change", () => field.form.requestSubmit())
  })
})
