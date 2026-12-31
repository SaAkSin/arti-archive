# 아띠 아카이브
> 압축 파일을 만들고, 풀고, 목록을 읽는 아띠 스튜디오 컴포넌트

[libarchive](https://libarchive.org) 3.8.12를 씁니다. ZIP, 7z, TAR를 만들고, RAR, CAB, LHA, ISO까지 풉니다. 찾는 말: 압축, 압축 풀기, 알집, 반디집, zip, unzip, 7z, 7-zip, rar, tar, gz, archive, ZipTV, Abbrevia, `TZipFile`, `TArchiveList`, `TArchiveExtractor`, `TArchiveMaker`.

## 설치

프로젝트 폴더에서 `arti add saaksin/arti-archive`를 실행합니다. 저장소를 직접 받았다면 아띠 스튜디오의 **Component > Install Packages...**에서 **Add File...**을 누르고 `packages/ArtiArchiveComponents.dpk`를 고릅니다.

libarchive는 따로 설치하지 않습니다. 아띠 스튜디오 0.2.2 이상에서 이 컴포넌트를 쓰는 프로그램을 빌드하면 라이브러리가 함께 들어갑니다. IDE 밖에서 컴파일했으면 `arti bundle <프로그램>`을 실행합니다. 앱에서 차지하는 크기는 2MB쯤입니다.

## 사용 예

팔레트의 **Archive** 쪽에서 컴포넌트를 폼에 놓습니다.

```pascal
{ 만들기. 형식은 이름의 끝(.zip, .7z, .tar.gz ...)으로 정합니다. }
ArchiveMaker1.FileName := '/Users/me/자료.zip';
ArchiveMaker1.Files.Add('/Users/me/문서');
ArchiveMaker1.Files.Add('/Users/me/사진.jpg');
ArchiveMaker1.Make;

{ 풀기. 형식은 내용을 보고 알아냅니다. }
ArchiveExtractor1.FileName := OpenDialog1.FileName;
ArchiveExtractor1.Folder := '/Users/me/풀린 자료';
ArchiveExtractor1.ExtractAll;

{ 목록 }
ArchiveList1.FileName := OpenDialog1.FileName;
ArchiveList1.GetNames(Memo1.Lines);
```

진행률을 보이고, 암호를 묻고, 취소할 수 있습니다.

```pascal
procedure TForm1.ArchiveExtractor1Progress(Sender: TObject; const Name: string; Done, Total: Int64;
  var Cancel: Boolean);
begin
  if Total > 0 then
    ProgressBar1.Position := Done * 100 div Total;
  Application.ProcessMessages;
  Cancel := FStopped;
end;

procedure TForm1.ArchiveExtractor1Password(Sender: TObject; const Name: string; Attempt: Integer;
  var Password: string);
begin
  { 틀리면 Attempt가 커지며 다시 묻습니다. 빈 글이면 그만둡니다. }
  Password := InputBox('암호', Name, '');
end;
```

## 형식

| 형식 | 풀기 | 만들기 | 암호 |
| --- | --- | --- | --- |
| ZIP (ZIP64 포함) | O | O | 풀기와 만들기. AES-256, AES-128, 옛 방식 |
| 7z | O | O | 안 됩니다 |
| TAR, TAR.GZ, TAR.BZ2, TAR.XZ, TAR.ZST | O | O | 형식에 암호가 없습니다 |
| RAR 4, RAR 5 | O | 안 됩니다 | 안 됩니다 |
| CAB, LHA/LZH, ISO, CPIO, RPM, AR/DEB | O | 안 됩니다 | |
| 파일 하나를 압축한 GZ, BZ2, XZ, ZST, LZ4, Z | O | 안 됩니다 | |
| 나뉜 파일: `x.part1.rar`, `x.r00`, `x.7z.001`, `x.zip.001` | O | 안 됩니다 | |

암호가 있는 7z와 RAR은 libarchive가 풀지 못해 오류를 냅니다. RAR은 규격의 주인이 만드는 것을 허락하지 않습니다.

옛 한글 윈도우즈에서 만든 ZIP의 이름(코드 페이지 949)도 제대로 나옵니다. Mac에서 만들어 자음과 모음이 나뉜 이름은 합칩니다. 다른 나라의 옛 ZIP은 `NameCodePage`를 바꿉니다.

## TArchiveMaker

| 속성, 메서드 | 뜻 |
| --- | --- |
| `FileName` | 만들 파일. 끝까지 잘 되었을 때만 옛 파일과 바꿉니다 |
| `Files` | 넣을 파일과 폴더. 폴더는 안의 것까지 모두 넣습니다 |
| `Add(Path, Name)` | 다른 이름으로 넣기. 폴더에 빈 이름을 주면 그 안의 것을 맨 위에 넣습니다 |
| `Format` | `afAuto`(이름으로 정함), `afZip`, `af7z`, `afTar`, `afTarGz`, `afTarBz2`, `afTarXz`, `afTarZst` |
| `Level` | 0(압축 안 함. `afTarBz2`는 1과 같고 `afTarZst`는 가장 약한 압축)~9(가장 작게). -1은 형식의 보통 값 |
| `Password`, `Encryption` | ZIP만. `aeAES256`, `aeAES128`, `aeTraditional`. 파일의 이름은 가려지지 않습니다 |
| `Make` | 만들고 넣은 수를 돌려줍니다 |
| `Clear` | 넣을 것의 목록을 비웁니다 |

윈도우즈의 탐색기는 AES로 잠근 ZIP을 풀지 못하는 것으로 알려져 있습니다. 탐색기로 열 사람에게는 `aeTraditional`로 만들지만, 이 방식은 쉽게 풀리므로 중요한 자료에는 쓰지 않습니다. 다른 프로그램에서도 열 ZIP이면 암호를 영문자와 숫자, 기호로 정하세요. 한글 암호는 UTF-8로 쓰는데, 프로그램마다 인코딩이 달라 맞는 암호도 틀렸다고 할 수 있습니다.

## TArchiveExtractor

| 속성, 메서드 | 뜻 |
| --- | --- |
| `ExtractAll` | `Folder`에 모두 풀고 수를 돌려줍니다 |
| `Extract(['a.txt', '폴더'])` | 이 파일과 폴더만 |
| `ExtractTo(Name, Stream)` | 파일 하나를 스트림으로 |
| `Test` | 쓰지 않고 끝까지 읽어 파일이 온전한지 봅니다 |
| `Overwrite` | 있는 파일을 `aoReplace`(바꿈), `aoSkip`(그대로 둠), `aoRename`(`x (2).txt`), `aoError` |
| `OnItem` | 풀 곳의 이름을 바꾸거나 빼기 |
| `MaxTotalSize` | 풀린 크기의 한도. 모르는 사람의 파일을 받는 서버에서 정합니다 |
| `Warnings` | 풀지 않은 장치 파일과 폴더 밖을 가리키는 링크 |

`Folder` 밖에는 쓰지 않습니다. `../`로 나가려는 이름은 오류이고, `Folder` 안에 있던 링크를 지나서도 쓰지 않습니다. 윈도우즈에서는 심볼릭 링크를 만들지 않고 `Warnings`에 적습니다.

## TArchiveList

`Count`, `Items[]`(`Name`, `Kind`, `Size`, `Modified`, `Encrypted`, `LinkTarget`), `IndexOf`, `GetNames`, `FormatName`, `TotalSize`, `Encrypted`. TAR.GZ처럼 통째로 압축된 파일은 목록을 읽을 때도 끝까지 풀어야 해서 오래 걸립니다.

## 코드에서만 쓰기

세 컴포넌트는 VCL을 쓰지 않아 서버와 콘솔 프로그램에서도 `Create(nil)`로 만들어 씁니다. 파일 없이 스트림으로 하려면 유닛 `ArtiArchive.Files`를 씁니다.

```pascal
Writer := TArchiveWriter.Create(Response, afZip);
try
  Writer.AddText('읽어 보세요.txt', '안녕하세요');
  Writer.AddStream('표.xlsx', Sheet);
  Writer.Finish;
finally
  Writer.Free;
end;

Reader := TArchiveReader.Create(Upload);
try
  while Reader.Next do
    if Reader.Item.Kind = akFile then
      Reader.SaveTo(Target);
finally
  Reader.Free;
end;
```

메서드는 일이 끝나야 돌아옵니다. 큰 파일은 스레드에서 부르세요. 컴포넌트 하나는 한 번에 한 스레드에서만 씁니다. 이름은 어디서나 UTF-8이고 폴더는 `/`로 나눕니다.

## 아직 안 되는 것

- 있는 압축 파일에 더하거나 지우기. 새로 만들어야 합니다.
- 나뉜 압축 파일 만들기, `.z01`로 나뉜 ZIP 읽기, 실행 파일로 풀리는 압축 만들기
- 암호가 있는 7z와 RAR
- 형식 XAR(Mac의 `.pkg`), ACE, ZOO, ARJ

## 플랫폼

macOS 11 이상(Apple Silicon, Intel), 윈도우즈 10 이상, 리눅스 x86-64(glibc 2.28 이상)입니다.

## 라이브러리 새로 만들기

1. `scripts/sources.sh`의 태그와 커밋, `scripts/collect-notices.sh`의 버전을 고칩니다.
2. 버전이 같으면 `scripts/publish-libarchive.sh`의 `RELEASE` 끝 번호를 올립니다.
3. `main`에 병합하면 GitHub Actions의 **Libraries**가 네 플랫폼에서 빌드하고 시험한 뒤 릴리스를 만듭니다.
4. 작업의 요약에 나온 해시와 릴리스의 주소를 `arti.json`의 `libraries`에 적습니다.
5. 패키지의 새 버전 태그를 올립니다.

libarchive는 보안 수정이 잦습니다. 새 버전이 나오면 따라가는 것이 좋습니다.

## 시험

```sh
scripts/build-libarchive.sh linux64    # 처음 한 번. 몇 분 걸립니다
ARTI_STUDIO=../arti-studio tests/run.sh
```

`tests/run-archive.sh`는 Free Pascal만 있으면 되고, 폼과 팔레트의 시험은 뺍니다. `tests/archives`의 RAR, CAB, LZH는 libarchive의 시험 파일(BSD 2-Clause)이고, 나머지는 `tests/make-archives.py`와 7-Zip으로 만들었습니다.

## 라이선스

이 패키지는 [MIT](LICENSE)입니다. libarchive는 BSD 2-Clause이고, 함께 들어 있는 zlib, bzip2, liblzma(0BSD), Zstandard(BSD), LZ4(BSD), Mbed TLS(Apache 2.0, 리눅스만)도 소스가 공개되지 않은 앱에 넣을 수 있습니다. 빌드할 때 함께 들어간 `licenses` 폴더(Mac의 앱은 `Contents/Resources/Licenses`)를 빼지 않으면 됩니다.
