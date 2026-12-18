# Date fields

Date fields use the browser’s native date control (`<input type="date">`). The value is `YYYY-MM-DD`.

Week, month, time, and datetime-local fields stay on their own browser controls. Django date widgets render from `horilla_theme/templates/django/forms/widgets/date.html` (and the date branch of `text.html` and `datetime.html`). Theme templates win when an app template has the same name.
