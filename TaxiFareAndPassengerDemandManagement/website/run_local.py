from app import app, login_required
from trip_pages import register_trip_pages
from trip_entry_pages import register_trip_entry_pages
from insight_pages import register_insight_pages
from admin_registration import register_admin_pages
from question_pages import register_question_pages


register_trip_pages(app, login_required)
register_trip_entry_pages(app, login_required)
register_insight_pages(app, login_required)
register_admin_pages(app, login_required)
register_question_pages(app, login_required)

if __name__ == '__main__':
    app.run(host='127.0.0.1', port=5000, debug=False)
