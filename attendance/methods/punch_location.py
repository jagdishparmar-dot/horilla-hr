"""
Which named place (a ``geofencing.GeoLocation``) an employee punches at.

The rules about *whether* a punch is allowed live in ``punch_restrictions`` and are upstream's. This module only
answers the questions our mobile app and the attendance list ask on top of that:

* which locations reach an employee (their "work site" as the app shows it);
* which of them a given punch landed in, so the punch can be recorded against it;
* the coordinates a punch carried.
"""

from attendance.methods.punch_restrictions import _covers, _rules, has_company


def punch_coordinates(request):
    """Latitude and longitude submitted with a punch, or (None, None)."""

    def _read(source, name):
        if source is None:
            return None
        if source is request:
            value = getattr(request, name, None)
        else:
            value = source.get(name)
        if value in (None, ""):
            return None
        try:
            return float(value)
        except (TypeError, ValueError):
            return None

    sources = []
    data = getattr(request, "data", None)
    if hasattr(data, "get"):
        sources.append(data)
    # a browser punch is a POST (the form carries the position)
    posted = getattr(request, "POST", None)
    if hasattr(posted, "get"):
        sources.append(posted)
    query = getattr(request, "GET", None)
    if query is not None:
        sources.append(query)
    sources.append(request)

    def pick(name):
        for source in sources:
            value = _read(source, name)
            if value is not None:
                return value
        return None

    return pick("latitude"), pick("longitude")


def reaching_locations(employee, company=None):
    """The company's active locations that reach ``employee``, by name. Empty for an employee with no company."""
    from geofencing.models import GeoLocation

    if employee is None or not has_company(employee):
        return []
    company = company or employee.get_company()
    return sorted(
        (
            location
            for location in _rules(GeoLocation, company)
            if _covers(location, employee)
        ),
        key=lambda location: (location.name.lower(), location.pk),
    )


def punch_geolocation(employee, latitude=None, longitude=None):
    """
    The location a punch is recorded against, or None.

    With a position, the reaching location it is inside (the one it is deepest inside when several contain it).
    Without one, the employee's only reaching location when there is exactly one, since there is no ambiguity;
    a position outside every location, or several candidates and no position, records nothing.
    """
    from geopy.distance import geodesic

    locations = reaching_locations(employee)
    if not locations:
        return None
    if latitude is None or longitude is None:
        return locations[0] if len(locations) == 1 else None
    try:
        here = (float(latitude), float(longitude))
    except (TypeError, ValueError):
        return None
    inside = []
    for location in locations:
        distance = geodesic((location.latitude, location.longitude), here).meters
        if distance <= location.radius_in_meters:
            inside.append((distance - location.radius_in_meters, location.pk, location))
    return min(inside)[2] if inside else None
