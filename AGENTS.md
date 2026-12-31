# AI 에이전트의 지침

아띠 스튜디오 패키지입니다. 만들고 배포하는 규칙은 아띠 스튜디오 저장소(`SaAkSin/arti-studio`)의 `docs/package-authoring.md`를 따릅니다.

- 고친 뒤에 `ARTI_STUDIO=<아띠 스튜디오의 폴더> tests/run.sh`를 실행합니다. 라이브러리가 없으면 먼저 `scripts/build-libarchive.sh linux64`를 실행합니다.
- 유닛을 더하면 `.dpk`의 `contains`에도 적습니다.
- libarchive의 함수를 더 쓰면 `native/exports.txt`와 `src/ArtiArchive.Lib.pas`에 같은 순서로 적고, 라이브러리의 새 릴리스를 만듭니다.
- libarchive를 부르는 동안에는 `arti_archive_enter`와 `arti_archive_leave`를 씁니다. 없으면 한글 이름을 바꾸지 못합니다.
- libarchive가 부르는 파스칼 함수에서 예외가 나가지 않게 합니다. `FFailure`에 두었다가 돌아온 뒤에 냅니다.
- 압축 파일의 이름과 링크를 믿지 않습니다. 폴더 밖에 쓰지 않는지 `tests/ArchiveTests.dpr`의 `TestSafety`에서 확인합니다.
- `src`의 유닛은 VCL을 쓰지 않습니다. 서버에서도 씁니다.
- 라이브러리에 GPL인 LZO를 넣지 않습니다.
- 소스의 주석은 영어로, 문서와 커밋 메시지는 한국어로 씁니다.
- 릴리스와 버전 태그는 사용자가 정합니다.
