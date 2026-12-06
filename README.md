# 한밭 라이프 (hanbat_campus_app)

국립한밭대학교 학생을 위한 **대학생활 통합 앱**입니다.
학식, 통학버스, 소모임, 분실물, 맛집, 학사일정처럼 매일 찾아보는 학교생활 정보를 한 앱에 모았습니다.

> 오픈소스 SW 프로그래밍 팀 프로젝트 · Flutter + Firebase

## 주요 기능과 담당

| 기능 | 내용 | 담당 | 폴더 |
| --- | --- | --- | --- |
| 캠퍼스 · 학식 · 헬스장 | 건물 정보, 학생식당·기숙사 식단 (주 1회 크롤링) | 임경중 | `lib/building`, `lib/meal` |
| 셔틀 · 카풀 | 통학 임차버스 시간표·노선 지도, 카풀 모집 | 김명재 | `lib/shuttle_carpool` |
| 분실물 찾기 | 분실물 등록, 비슷한 물건 추천 | 권수웅 | `lib/lost_found` |
| 맛집 · 메뉴 룰렛 | 학교 주변 맛집 목록·지도, 찜, 중복 없는 맛집 뽑기, 카테고리 룰렛 | 김연수 | `lib/restaurant`, `lib/roulette` |
| 익명 채팅 | 1:1·소모임 채팅방 | 여창건 | `lib/chat` |
| 소모임 모집 · 메인 UI | 소모임 모집·참여, 홈 화면, 알림함, 학사일정 | 이승현 | `lib/club`, `lib/home`, `lib/notifications`, `lib/schedule`, `lib/app` |

## 기술 스택

- **앱**: Flutter (Dart) · Android / iOS / Web
- **서버**: Firebase
  - Cloud Firestore: 소모임, 카풀, 분실물처럼 실시간으로 바뀌는 데이터
  - Firebase Authentication (익명 로그인): 회원가입 없이 기기마다 고유 ID 발급
- **지도**: flutter_map + OpenStreetMap (API 키 필요 없음)
- **정적 데이터**: `assets/data/*.json` (식단, 학사일정, 버스 시간표, 건물, 맛집)
- **데이터 수집**: Python 크롤러 (`tools/`)
- **협업**: Git · GitHub (브랜치 → Pull Request → 리뷰 후 main 병합)

## 처음 실행하기

1. [Flutter SDK](https://docs.flutter.dev/get-started/install)를 설치합니다.
2. 레포를 받고 패키지를 설치합니다.
   ```bash
   git clone https://github.com/lsh4749/hanbat_campus_app.git
   cd hanbat_campus_app
   flutter pub get
   ```
3. 실행합니다.
   ```bash
   flutter run -d chrome     # 웹 (가장 간단)
   flutter run               # 연결된 안드로이드 기기·에뮬레이터
   ```

> 앱을 실행하면 `macos/`, `windows/` 아래 파일이 자동으로 바뀔 수 있습니다.
> 커밋하지 말고 `git restore macos windows`로 되돌려 주세요.

## 폴더 구조

```
lib/
├─ main.dart               # Firebase 초기화, 익명 로그인, 알림 시작
├─ app/                    # 공통 테마(AppTheme), 하단 탭(MainShell), 공통 위젯
├─ home/                   # 홈 벤토 화면, 더보기
├─ club/                   # 소모임 모집
├─ notifications/          # 알림함 (새 소모임·분실물, 내 모임 참여, 채팅, 일정)
├─ schedule/               # 학사일정
├─ meal/  building/        # 학식, 캠퍼스
├─ shuttle_carpool/        # 셔틀·카풀, 임차버스 지도
├─ lost_found/             # 분실물
├─ restaurant/  roulette/  # 맛집, 메뉴 룰렛
└─ chat/                   # 채팅
assets/data/               # 앱에 함께 들어가는 JSON 데이터
tools/                     # 데이터 크롤러 (Python)
firestore.rules            # Firestore 보안 규칙
```

## 데이터 갱신 (크롤러)

크롤러는 **파이썬 기본 라이브러리만** 써서 따로 설치할 패키지가 없습니다.
레포 최상위 폴더에서 실행한 뒤, 바뀐 JSON 파일을 커밋하면 앱에 반영됩니다.
학교 서버에 부담이 가지 않도록 아래 주기만 지켜 주세요.

| 데이터 | 명령어 | 결과 파일 | 실행 주기 |
| --- | --- | --- | --- |
| 학식 · 기숙사 식단 | `python tools/crawl_meals.py` | `assets/data/meals.json` | 일주일에 한 번 (월요일 오전) |
| 학사일정 (학부) | `python tools/crawl_schedule.py` | `assets/data/academic_schedule.json` | 학년도마다 한 번 (2월 말), 일정 변경 공지가 있을 때 |

- `--dry-run`을 붙이면 파일은 그대로 두고 결과만 출력합니다.
- 학사일정은 `--year 2027`처럼 학년도를 직접 정할 수 있습니다. (기본: 오늘 기준 학년도, 3월에 바뀜)
- 학사일정 크롤러는 교원용 일정(성적입력, 수강취소 승인)과 수업일수 기준선을 빼고, 이름을 짧게 다듬어 종류(수강·등록금·성적·행사·계절학기·공휴일)를 붙입니다.
- 결과 JSON은 스크립트가 만든 파일이라 직접 고치지 말고 스크립트를 다시 실행해 주세요.
- 임차버스 시간표(`commuter_bus.json`), 건물·맛집 데이터는 손으로 정리한 파일입니다. 바뀌면 파일을 직접 고쳐 주세요.

### 데이터 출처

| 데이터 | 출처 |
| --- | --- |
| 학식 | [국립한밭대학교 금주의 식단](https://www.hanbat.ac.kr/prog/carteGuidance/kor/sub06_030301/C1/calendar.do) |
| 기숙사 식단 | [한밭대 생활관 식단표](https://dorm.hanbat.ac.kr/life-meal) |
| 학사일정 | [국립한밭대학교 학사일정(학부)](https://www.hanbat.ac.kr/prog/schafsSchdul/kor/sub05_0201/A/scheduleList.do) |
| 임차버스 | [국립한밭대학교 통학버스 안내](https://www.hanbat.ac.kr/kor/sub06_0202.do), 정류장 좌표: 국토교통부 전국 버스정류장 위치정보 |
| 맛집 위치·영업시간 | 카카오맵 장소 검색 (2026-12-06 확인, 손으로 정리) |
| 지도 타일 | © OpenStreetMap contributors |

## Firebase 설정

- **익명 로그인**: Firebase 콘솔 → Authentication → 로그인 방법에서 **익명**이 켜져 있어야 합니다. 꺼져 있으면 `admin-restricted-operation` 오류가 납니다.
- **보안 규칙**: `firestore.rules`를 고친 뒤에는 Firebase 콘솔 → Firestore Database → 규칙 탭에 전체를 붙여넣고 **게시**해야 적용됩니다.
  - `clubs`(소모임)는 전용 규칙으로 보호합니다. 작성자만 수정·삭제할 수 있고, 참여·나가기는 본인만, 정원 초과와 종료된 모임 참여는 막습니다.
  - 다른 컬렉션은 담당자가 전용 규칙을 만들기 전까지 "로그인한 사용자면 읽기·쓰기 허용"입니다. 전용 규칙을 추가하면 맨 아래 공통 규칙에서 그 컬렉션을 제외해 주세요.

## 협업 규칙

1. **작업 전 main 최신으로 받기**
   ```bash
   git switch main
   git pull
   flutter pub get      # 패키지가 추가됐을 수 있어요
   ```
2. **기능마다 브랜치 만들기**: `feature/기능-이름`
   ```bash
   git switch -c feature/club-improve
   ```
3. **커밋 메시지**: `feat(club): 모집글 수정 기능 추가` 형식
   (`feat` 기능 · `fix` 버그 · `design` UI · `refactor` 리팩토링 · `docs` 문서 · `chore` 설정)
4. **push 후 Pull Request**: PR 양식(`.github/pull_request_template.md`)이 자동으로 채워지니 빈칸을 채워 주세요. **AI 사용 여부**(도구, 프롬프트, 활용 범위)도 꼭 적어 주세요.
5. **PR을 올리면 단톡방에 알리기**: 리뷰 후 main에 병합합니다. main에 직접 병합하지 않습니다.
6. **다른 사람 담당 폴더를 고칠 때**는 먼저 담당자와 이야기한 뒤 작업합니다.
