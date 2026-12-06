#!/usr/bin/env python3
"""한밭대 학부 학사일정을 모아 assets/data/academic_schedule.json 으로 저장한다.

사용법 (레포 최상위 폴더에서):
    python tools/crawl_schedule.py              # 이번 학년도 일정으로 갱신
    python tools/crawl_schedule.py --year 2027  # 학년도를 직접 지정
    python tools/crawl_schedule.py --dry-run    # 파일은 그대로 두고 결과만 출력

- 파이썬 기본 라이브러리만 써서 따로 설치할 패키지가 없습니다.
- 학교 홈페이지 '학사일정(학부)' 페이지가 내부적으로 부르는 JSON(getScheduleList.do)을
  한 번 요청합니다. 학사일정은 1년에 한 번 정해지므로 학기 시작 전에 한 번만 실행해 주세요.
- 학생에게 필요 없는 일정(교원용 성적입력·수강취소 승인, 수업일수 기준선 등)은 빼고,
  일정 이름을 짧게 다듬은 뒤 종류(수강·등록금·성적·행사·계절학기·공휴일)를 붙입니다.
"""

from __future__ import annotations

import argparse
import datetime as dt
import json
import re
import sys
import urllib.parse
import urllib.request
from operator import itemgetter
from pathlib import Path
from typing import Callable

SOURCE_PAGE = "https://www.hanbat.ac.kr/prog/schafsSchdul/kor/sub05_0201/A/scheduleList.do"
SOURCE_API = "https://www.hanbat.ac.kr/prog/schafsSchdul/kor/sub05_0201/A/getScheduleList.do"
SOURCE_NAME = "국립한밭대학교 홈페이지 > 학사 및 장학정보 > 학사일정(학부)"

OUTPUT = Path(__file__).resolve().parent.parent / "assets" / "data" / "academic_schedule.json"
USER_AGENT = "Mozilla/5.0 (hanbat_campus_app schedule crawler; student project)"

Predicate = Callable[[str], bool]


# ---------------------------------------------------------------------------
# 가져오기
# ---------------------------------------------------------------------------
def fetch(year: int) -> list[dict]:
    """학교 API는 월별로 묶은 목록을 준다: [{"month": "03", "list": [...]}, ...]"""
    body = urllib.parse.urlencode({"searchKeywordFrom": year, "searchCondition2": "A"}).encode()
    req = urllib.request.Request(SOURCE_API, data=body, headers={
        "User-Agent": USER_AGENT,
        "Content-Type": "application/x-www-form-urlencoded; charset=UTF-8",
    })
    with urllib.request.urlopen(req, timeout=15) as res:
        return json.loads(res.read().decode("utf-8")) or []


def flatten(months: list[dict]) -> list[dict]:
    """월별 묶음을 풀어서 일정 한 건씩의 목록으로 만든다."""
    # [수업 적용] 리스트 컴프리헨션: 이중 for로 월별 묶음을 한 줄로 펼친다.
    return [item for month in months for item in month.get("list", [])]


def current_school_year(today: dt.date) -> int:
    """학년도는 3월에 바뀐다. (2027년 1~2월은 2026학년도)"""
    return today.year if today.month >= 3 else today.year - 1


# ---------------------------------------------------------------------------
# 거르기: 학생에게 필요 없는 일정
# ---------------------------------------------------------------------------
# [수업 적용] 클로저 (04강): words를 기억하는 판별 함수를 만들어 돌려준다.
def contains(*words: str) -> Predicate:
    """words 중 하나라도 들어 있으면 True인 함수를 만든다. (words를 기억하는 클로저)"""
    return lambda subject: any(w in subject for w in words)


# [수업 적용] 일급 함수 (02강): 함수(람다 포함)를 리스트에 담아 두고 any()로 차례로 검사한다.
EXCLUDE: list[Predicate] = [
    contains("수업일수"),                    # 1/4선, 1/2선 같은 기준선
    contains("(교원)", "성적입력", "성적전산처리"),  # 교수·학교 업무
    lambda s: s.endswith("현장실습 기간"),     # 한 학기 내내 이어지는 기간 (신청 기간은 남김)
]


def is_excluded(subject: str) -> bool:
    return any(rule(subject) for rule in EXCLUDE)


# ---------------------------------------------------------------------------
# 이름 다듬기
# ---------------------------------------------------------------------------
REPLACEMENTS = [
    (r"(\d{4})학년도 제(\d)학기", r"\1-\2학기"),   # 2027학년도 제1학기 → 2027-1학기
    (r"제(\d)학기", r"\1학기"),
    (r"\(관심과목장바구니담기\)", "(장바구니)"),
    (r"\((학생)\)", ""),
    (r"\(연휴\)", " 연휴"),
    (r"재학생 ", ""),
    (r" 기간$", ""),
    (r",\s*| 및 ", " · "),
]
RENAME = {"1월 1일": "신정", "기독탄신일": "성탄절"}


def clean(subject: str, month: int) -> str:
    s = subject.strip()
    # "3·1절, 1학기 개시일" / "개강, 2학기 개시일" → 개시일은 빼고 남긴다
    s = ", ".join(p for p in s.split(", ") if "개시일" not in p)
    for pattern, repl in REPLACEMENTS:
        s = re.sub(pattern, repl, s)
    s = RENAME.get(s, s)
    if s == "개강":  # 3월이면 1학기, 9월이면 2학기
        s = f"{1 if month < 9 else 2}학기 개강"
    return s.strip()


# ---------------------------------------------------------------------------
# 종류 붙이기: 앞에서부터 처음 맞는 규칙의 종류를 쓴다
# ---------------------------------------------------------------------------
TYPE_RULES: list[tuple[str, Predicate]] = []


# [수업 적용] 데코레이터 (04강): @rule("...")을 붙인 함수를 TYPE_RULES 목록에 자동 등록한다.
# (수업의 @promotion 데코레이터로 전략 함수를 등록하는 예제와 같은 구조)
def rule(type_name: str):
    """함수를 종류 판별 규칙으로 등록하는 데코레이터. 등록한 순서대로 검사한다."""
    def register(func: Predicate) -> Predicate:
        TYPE_RULES.append((type_name, func))
        return func
    return register


HOLIDAYS = {"3·1절", "노동절", "어린이날", "부처님오신날", "현충일", "제헌절", "광복절",
            "개천절", "한글날", "성탄절", "신정", "설날", "추석"}


@rule("holiday")
def is_holiday(s: str) -> bool:
    return s.split()[0] in HOLIDAYS or s.startswith("대체공휴일") or "선거" in s


@rule("tuition")
def is_tuition(s: str) -> bool:
    return "등록금" in s


@rule("grade")
def is_grade(s: str) -> bool:
    return "성적" in s or "강의평가" in s


@rule("course")
def is_course(s: str) -> bool:
    return "수강" in s or "현장실습 신청" in s


@rule("vacation")
def is_vacation(s: str) -> bool:
    return "계절학기" in s


# [수업 적용] 전략 패턴 (03강): 등록된 규칙 함수를 순서대로 시도해 처음 맞는 종류를 고른다.
def classify(subject: str) -> str:
    return next((name for name, test in TYPE_RULES if test(subject)), "event")


# ---------------------------------------------------------------------------
# 변환 · 저장
# ---------------------------------------------------------------------------
def to_event(item: dict) -> dict:
    start = item["bgnde"][:10]   # "2026-03-03 00:00:00.0" → "2026-03-03"
    end = item["endde"][:10]
    title = clean(item["subject"], int(start[5:7]))
    event = {"title": title, "start": start}
    if end != start:
        event["end"] = end
    event["type"] = classify(title)
    return event


def build_events(items: list[dict]) -> list[dict]:
    events = [to_event(i) for i in items if not is_excluded(i["subject"])]
    # 시작일 순, 같은 날이면 제목 순 (파이썬 정렬은 안정 정렬)
    # [수업 적용] operator.itemgetter (02강): 정렬 기준 함수를 직접 만들지 않고 itemgetter로 넘긴다.
    return sorted(events, key=itemgetter("start", "title"))


def dump(events: list[dict], year: int, today: dt.date) -> str:
    """일정 하나를 한 줄로 써서 파일을 읽기 쉽게 만든다."""
    head = {
        "note": "tools/crawl_schedule.py가 만든 파일이에요. 직접 고치지 말고 스크립트를 다시 실행해 주세요. "
                "type: course(수강) | tuition(등록금) | grade(성적·강의평가) | event(행사) | "
                "vacation(방학·계절학기) | holiday(공휴일)",
        "sourceName": SOURCE_NAME,
        "source": SOURCE_PAGE,
        "schoolYear": year,
        "updatedAt": today.isoformat(),
    }
    lines = ["{"]
    lines += [f"  {json.dumps(k, ensure_ascii=False)}: {json.dumps(v, ensure_ascii=False)}," for k, v in head.items()]
    lines.append('  "events": [')
    lines += [f"    {json.dumps(e, ensure_ascii=False)}{',' if i < len(events) - 1 else ''}"
              for i, e in enumerate(events)]
    lines += ["  ]", "}", ""]
    return "\n".join(lines)


def main() -> int:
    ap = argparse.ArgumentParser(description="한밭대 학부 학사일정 크롤러")
    ap.add_argument("--year", type=int, help="학년도 (기본: 오늘 기준 학년도)")
    ap.add_argument("--dry-run", action="store_true", help="파일에 쓰지 않고 결과만 출력")
    ap.add_argument("--from-file", type=Path, help="(테스트용) 미리 저장한 API 응답 JSON으로 실행")
    args = ap.parse_args()

    today = dt.date.today()
    year = args.year or current_school_year(today)
    try:
        if args.from_file:
            months = json.loads(args.from_file.read_text(encoding="utf-8"))
        else:
            months = fetch(year)
    except Exception as e:  # noqa: BLE001
        print(f"[오류] 학사일정을 가져오지 못했어요: {e}", file=sys.stderr)
        return 1

    items = flatten(months)
    events = build_events(items)
    if not events:
        print(f"{year}학년도 일정이 없어서 파일을 바꾸지 않았어요.", file=sys.stderr)
        return 1

    text = dump(events, year, today)
    if args.dry_run:
        print(text)
    else:
        OUTPUT.write_text(text, encoding="utf-8")
        print(f"저장했어요: {OUTPUT}")
    print(f"{year}학년도 일정 {len(items)}건 중 {len(events)}건 저장 (나머지는 교원용·기준선이라 제외)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
