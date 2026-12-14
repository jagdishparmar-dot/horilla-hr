"""
Turn punch coordinates into a display address.

Primary: Ola Maps reverse geocode when ``OLA_MAPS_API_KEY`` is set.
Fallback: Nominatim (geopy) if Ola is unset or fails.

Used at clock-in/out only. Soft-fails so attendance still saves lat/lng.
"""

from __future__ import annotations

import json
import logging
import os
import urllib.error
import urllib.parse
import urllib.request
import uuid

from geopy.geocoders import Nominatim

logger = logging.getLogger(__name__)

_USER_AGENT = "horilla_attendance_punch"
_OLA_HOST = "https://api.olamaps.io"
_OLA_PATH = "/places/v1/reverse-geocode"


def reverse_geocode_address(latitude, longitude) -> str | None:
    """
    Reverse-geocode a point to a single address string, or None.

    Soft-fails on missing coords, network errors, or empty provider results.
    """
    if latitude is None or longitude is None:
        return None
    try:
        lat = float(latitude)
        lng = float(longitude)
    except (TypeError, ValueError):
        return None

    api_key = (os.environ.get("OLA_MAPS_API_KEY") or "").strip()
    if api_key:
        address = _ola_reverse_geocode(lat, lng, api_key)
        if address:
            return address

    return _nominatim_reverse_geocode(lat, lng)


def _ola_reverse_geocode(lat: float, lng: float, api_key: str) -> str | None:
    query = urllib.parse.urlencode(
        {
            "latlng": f"{lat},{lng}",
            "api_key": api_key,
            "language": "en",
        }
    )
    url = f"{_OLA_HOST}{_OLA_PATH}?{query}"
    request = urllib.request.Request(
        url,
        headers={
            "X-Request-Id": str(uuid.uuid4()),
            "Accept": "application/json",
            "User-Agent": _USER_AGENT,
        },
        method="GET",
    )
    try:
        with urllib.request.urlopen(request, timeout=8) as response:
            payload = json.loads(response.read().decode("utf-8"))
        return _ola_address_from_payload(payload)
    except urllib.error.HTTPError as exc:
        body = ""
        try:
            body = exc.read().decode("utf-8", errors="replace")[:500]
        except Exception:
            pass
        logger.warning(
            "Ola reverse-geocode HTTP %s for (%s, %s): %s",
            exc.code,
            lat,
            lng,
            body,
        )
    except Exception:
        logger.exception("Ola reverse-geocode failed for (%s, %s)", lat, lng)
    return None


def _ola_address_from_payload(payload) -> str | None:
    if not isinstance(payload, dict):
        return None

    for key in ("formatted_address", "formattedAddress", "address"):
        value = payload.get(key)
        if isinstance(value, str) and value.strip():
            return value.strip()

    results = payload.get("results")
    if isinstance(results, list):
        for item in results:
            if not isinstance(item, dict):
                continue
            for key in (
                "formatted_address",
                "formattedAddress",
                "name",
                "address",
            ):
                value = item.get(key)
                if isinstance(value, str) and value.strip():
                    return value.strip()

    return None


def _nominatim_reverse_geocode(lat: float, lng: float) -> str | None:
    try:
        geolocator = Nominatim(user_agent=_USER_AGENT, timeout=5)
        location = geolocator.reverse((lat, lng), exactly_one=True, language="en")
        if location is None:
            return None
        address = getattr(location, "address", None)
        if isinstance(address, str) and address.strip():
            return address.strip()
    except Exception:
        logger.exception(
            "Nominatim reverse_geocode_address failed for (%s, %s)", lat, lng
        )
    return None
