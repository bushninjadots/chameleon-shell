#!/usr/bin/env python3
"""Extract a day's events from a local iCalendar file."""

import datetime as dt
import json
import os
import pathlib
import sys
from zoneinfo import ZoneInfo


def agenda(path, day, zone_name):
    import gi

    gi.require_version("ICalGLib", "4.0")
    from gi.repository import ICalGLib as ical

    localtime = pathlib.Path("/etc/localtime").resolve().as_posix()
    zone_name = zone_name or os.environ.get("TZ", "").lstrip(":")
    if not zone_name and "/zoneinfo/" in localtime:
        zone_name = localtime.split("/zoneinfo/", 1)[1]
    zone = ZoneInfo(zone_name) if zone_name else None
    midnight = dt.datetime.combine(day, dt.time.min, zone)
    tomorrow = dt.datetime.combine(day + dt.timedelta(days=1), dt.time.min, zone)
    utc = ical.Timezone.get_utc_timezone()
    floating_zone = ical.Timezone.get_builtin_timezone(zone_name) if zone_name else utc
    start = int(midnight.timestamp())
    end = int(tomorrow.timestamp())
    lower = ical.Time.new_from_timet_with_zone(start, False, utc)
    upper = ical.Time.new_from_timet_with_zone(end, False, utc)
    with pathlib.Path(path).open("rb") as file:
        raw = file.read(8 * 1024 * 1024 + 1)
    if len(raw) > 8 * 1024 * 1024:
        raise ValueError("Calendar exceeds 8 MiB.")
    calendar = ical.Component.new_from_string(raw.decode("utf-8-sig"))
    if calendar is None or calendar.isa() != ical.ComponentKind.VCALENDAR_COMPONENT:
        raise ValueError("Choose a valid iCalendar file.")

    children = []
    event = calendar.get_first_component(ical.ComponentKind.VEVENT_COMPONENT)
    while event is not None:
        children.append(event)
        event = calendar.get_next_component(ical.ComponentKind.VEVENT_COMPONENT)

    overrides = set()
    for event in children:
        recurrence_id = event.get_recurrenceid()
        if not recurrence_id.is_null_time():
            override_zone = utc if recurrence_id.is_date() else recurrence_id.get_timezone() or floating_zone
            overrides.add((event.get_uid(), recurrence_id.as_timet_with_zone(override_zone)))

    result = []
    for event in children:
        first = event.get_dtstart()
        if first.is_null_time() or event.get_status() == ical.PropertyStatus.CANCELLED:
            continue
        is_all_day = first.is_date()
        floating = not is_all_day and first.get_timezone() is None
        is_master = event.get_recurrenceid().is_null_time()
        utc_day = int(dt.datetime.combine(day, dt.time.min, dt.timezone.utc).timestamp())
        event_start, event_end = (utc_day, utc_day + 86400) if is_all_day else (start, end)
        range_start = ical.Time.new_from_timet_with_zone(utc_day, False, utc) if floating or is_all_day else lower
        range_end = ical.Time.new_from_timet_with_zone(utc_day + 86400, False, utc) if floating or is_all_day else upper

        def display_timestamp(timestamp):
            if floating:
                wall_time = dt.datetime.fromtimestamp(timestamp, dt.timezone.utc).replace(tzinfo=zone)
                return int(wall_time.timestamp())
            return timestamp

        def append(_event, span, _data):
            begin = display_timestamp(span.get_start())
            finish = display_timestamp(span.get_end())
            if begin >= event_end or max(finish, begin + 1) <= event_start:
                return
            if is_master and (event.get_uid(), begin) in overrides:
                return
            clock = dt.datetime.fromtimestamp(begin, zone).strftime("%H:%M")
            result.append({
                "start": begin, "allDay": bool(is_all_day),
                "time": "" if is_all_day else clock,
                "title": event.get_summary() or "Untitled event",
            })

        event.foreach_recurrence(range_start, range_end, append, None)

    result.sort(key=lambda event: (not event["allDay"], event["start"], event["title"]))
    return result[:100]


if __name__ == "__main__":
    try:
        _, path, day, zone = sys.argv
        print(json.dumps({"events": agenda(path, dt.date.fromisoformat(day), zone)}))
    except (ImportError, ValueError, OSError, RuntimeError) as error:
        print(json.dumps({"error": str(error)}))
