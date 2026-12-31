arti-archive가 앱에 함께 넣는 libarchive 3.8.12의 라이브러리입니다. 패키지의 버전이 아니라 라이브러리 파일을 보관하는 릴리스입니다. 아띠 스튜디오와 `arti`가 필요한 파일을 자동으로 받으므로 직접 내려받지 않아도 됩니다.

| 파일 | 플랫폼 | 필요한 것 |
| --- | --- | --- |
| `macos-arm64.tar.gz` | macOS Apple Silicon | macOS 11.0 이상 |
| `macos-x64.tar.gz` | macOS Intel | macOS 11.0 이상 |
| `linux64.tar.gz` | 리눅스 x86-64 | glibc 2.28 이상 |
| `win64.tar.gz` | 윈도우즈 x86-64 | 윈도우즈 10 이상 |

- **들어 있는 것:** libarchive, zlib, bzip2, liblzma, Zstandard, LZ4가 파일 하나에 들어 있습니다. 리눅스용에는 암호에 쓰는 Mbed TLS의 일부도 있습니다. libarchive에 `native/artiarchive.c` 하나를 더했고, 다른 것은 고치지 않았습니다.
- **라이선스:** 모두 소스가 공개되지 않은 앱에도 넣을 수 있는 라이선스입니다. 전문은 압축 파일의 `LICENSES.txt`에 있습니다. GPL인 LZO는 넣지 않았습니다.
- **주의:** `arti.json`이 이 릴리스의 주소와 해시를 가리킵니다. 파일을 바꾸거나 지우지 마세요.

`arti.json`에 적을 해시:
