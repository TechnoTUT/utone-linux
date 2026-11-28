# utone-linux

[English](README.md) | 日本語

学内DJイベント "The Utopia Tone" のエッジデバイス用の、最小構成の Debian (trixie) イメージです。[moip-toolkit](https://github.com/TechnoTUT/moip-toolkit)(NDI送受信・マルチビュー・デジタルサイネージ)、[booth-display](https://github.com/TechnoTUT/booth-display)(ブースディスプレイのコントローラ)、[dmxctl](https://github.com/TechnoTUT/dmxctl)(DMX照明コントローラ)を含みます。

デスクトップ環境やコンパイラは含まず、ルートファイルシステムは読み取り専用です。電源を入れると数秒でログインでき、各アプリは画面に直接(KMS/DRM)表示します。

> [!IMPORTANT]
> このリポジトリのソースは公開していますが、**ビルドしたイメージは公開していません**。イメージには、ビルド時に NDI のサイトから取得する NDI ランタイム(NDI SDK のライセンスでは再配布できません)が入っているためです。

## イメージ

リリースには次のファイルがあります。

| ファイル | 用途 |
|---|---|
| `utone-linux.img.xz` | USBメモリ・SSDに書き込むディスクイメージ(xz 圧縮)。**通常はこちら**。設定を保存する `utone-data` パーティション(1GiB)を含む |
| `utone-linux.img.bmap` | `bmaptool` でディスクイメージを速く書き込むための情報 |
| `utone-linux.iso` | DVD、または動作確認用。設定はRAMにのみ保存され、再起動で消える |
| `utone-linux.qcow2` | 仮想マシン用([仮想マシン](#仮想マシン)を参照) |
| `SHA256SUMS` | チェックサム(`sha256sum -c SHA256SUMS`) |

対象は UEFI の x86-64 PC です。セキュアブートは無効にしてください。

## 使い方

### 書き込み

ディスクイメージはディスク全体のイメージです。パーティションではなく、**USBメモリやディスク全体**に書き込みます。書き込み先のデータはすべて消えます。展開せずにそのまま書き込めます。

**Linux**(`/dev/sdX` は書き込み先。`lsblk` で必ず確認する):

```bash
# bmaptool があれば速い(空き領域を書かない)
sudo bmaptool copy --bmap utone-linux.img.bmap utone-linux.img.xz /dev/sdX

# bmaptool が無いとき
xz -dc utone-linux.img.xz | sudo dd of=/dev/sdX bs=4M conv=fsync status=progress
```

**Windows / Mac**: [balenaEtcher](https://etcher.balena.io/) または [Rufus](https://rufus.ie/) で `utone-linux.img.xz` を選択して書き込みます(Rufus の保存領域の設定は使いません)。

### 起動とログイン

1. USBメモリを挿して電源を入れ、UEFIのブートメニュー(F12・F11・Esc など、機種による)から選択します。ブートメニューは表示せずにすぐ起動します。表示したいときは、電源投入時にスペースキーを押し続けます
2. ユーザー `utone` でログインします。**初期状態ではパスワードはありません**。`sudo` もパスワードなしで使えます
3. SSH でも同じユーザーでログインできます(`ssh utone@<ホスト名>.local`)。IPアドレスはログイン時に表示されます

> [!WARNING]
> パスワードが無いため、同じネットワークにいる誰でもログインして `sudo` を使えます。会場のネットワークにつなぐ前に `passwd` でパスワードを設定してください(utone-data に保存されます)。

**ホスト名**: 起動時に、`utone-` に有線LANポートの MAC アドレスの下位 6 桁(16 進)を付けた名前(例: `utone-a1b2c3`)になります。台ごとに一意なホスト名と NDI の送信名(`<ホスト名> (TX)`)になります。好きな名前にするには `sudo hostnamectl set-hostname <名前>` を実行します(以後はその名前を使います)。

### 設定の保存(utone-data パーティション)

ルートファイルシステムは読み取り専用です。起動時に `utone-data` パーティションを `/data` にマウントし、その上に `/etc`・`/home`・`/var/lib` の変更を保存します。次の操作は再起動後も保持されます。

- `passwd`、`hostnamectl set-hostname`、`nmtui` によるWi-Fi・固定IPの設定
- `/etc/default/*` の編集、`systemctl enable` によるサービスの有効化
- サイネージの画像、booth-display と dmxctl の設定

**初期状態に戻す**: `sudo rm -rf /data/overlay` を実行して再起動します。

**容量を増やす**: `utone-data` は1GiBで作成されます。USBメモリに空きがあれば、別のLinuxで GParted 等を使ってパーティション `utone-data` を広げます(ラベルは変更しないでください)。

### サービス

すべて初期状態では無効です。設定は `/etc/default/<名前>` にあり、編集後に `sudo systemctl restart <名前>` で反映します。

| サービス | 内容 | 設定 |
|---|---|---|
| `moip-web` | moip-toolkit の Web UI(`http://<IP>:8000/`)。受信・マルチビュー・サイネージ | `/etc/default/moip-web` |
| `moip-rx` | NDI受信を全画面表示 | `/etc/default/moip-rx` の `MOIP_RX_SOURCE` にソース名 |
| `moip-tx` | キャプチャーボードを NDI で送信(`<ホスト名> (TX)`) | `/etc/default/moip-tx` |
| `booth` | booth-display(`http://<IP>:8080/`) | Web UI、または `/var/lib/booth-display/config.yaml` |
| `dmxctl` | dmxctl を全画面(KMS/DRM)で起動 | アプリ内で設定(`~utone/.config/dmxctl/`) |

```bash
sudo vi /etc/default/moip-rx           # 受信するソース名を設定
sudo systemctl enable --now moip-rx    # 起動し、次回から自動で起動
journalctl -u moip-rx -f               # ログを見る
```

画面に出力するもの(`moip-rx`、`moip-web` の受信/サイネージ、`dmxctl`)は、同時に1つだけ使えます。

### コマンド

サービスを使わずに、コンソールや SSH から直接起動することもできます。

```bash
nrx -s "<NDIソース名>"          # NDI受信(moip rx)
ntx                             # NDI送信(moip tx)。引数は ntx --help
nweb                            # moip-toolkit の Web UI(moip web)
moip signage /path/to/image.png # 画像を全画面表示
moip discover                   # NDI ソースの一覧
bth                             # booth-display
dmxctl kmsdrm                   # dmxctl(終了は Ctrl+Q)
```

各アプリの詳細は、それぞれの README を参照してください。

### NDI ランタイム

NDI ランタイム(`libndi.so.6`)は、ビルド時に公式 NDI SDK から取り出して `/usr/local/lib` に入れています。NDI の設定は `~/.ndi/ndi-config.v1.json` です。

ソースは TechnoTUT Network の NDI Discovery Server `10.12.230.254`(`ndi.svc.technotut.net`、AV VLAN 20。[TechnoTUT/Infra](https://github.com/TechnoTUT/Infra) を参照)で検出します。このサーバーに接続できないネットワークでは、ソースが見つかりません。ほかのネットワークで NDI を使うときは、このファイルの `"discovery"` を `""` にすると、mDNS で検出します。

## ISO の使い方

DVDに書き込むか、USBメモリに書き込んで(Rufus なら DDモード)起動します。ログインと使い方は `.img` と同じですが、保存先が無いため、**設定は再起動で消えます**。ラベルが `utone-data` の ext4 パーティションを持つディスクを接続しておくと、そこに保存されます。

## 仮想マシン

ディスクイメージを qcow2 に変換します。

```bash
make qcow2
qemu-system-x86_64 -enable-kvm -m 3072 -smp 2 -bios /usr/share/OVMF/OVMF_CODE.fd \
  -drive file=out/utone-linux.qcow2,if=virtio,format=qcow2 \
  -netdev user,id=n0 -device virtio-net-pci,netdev=n0
```

UEFI のファームウェア(OVMF)が必要です。

## ビルド方法

podman(または docker)と `make`・`git` があれば、ホストのOSは問いません(Windows では WSL2 を使います)。ビルドはコンテナの中で行います。

```bash
git clone --recursive https://github.com/TechnoTUT/utone-linux.git
cd utone-linux
make build
```

- `out/utone-linux.img`・`out/utone-linux.img.bmap`・`out/utone-linux.iso` ができます
- 2回目以降は、変更の無いアプリのビルドを省き、Debian のパッケージもキャッシュ(`cache/`)を使うため、数分で終わります
- ビルドすると、NDI SDK のライセンス(SDK のインストーラが表示するもの)に同意したことになります。NDI SDK は `cache/ndi` に保存し、再利用します。最新の SDK を取得するには `make update-ndi` を実行してからビルドします
- `make clean` はビルド結果を、`make purge` はキャッシュも削除します

### リリース

`v*` のタグ(例: `v26.12.0`)を push すると、GitHub Actions で `.github/workflows/build-image.yml` が動きます。イメージをビルドし、QEMU/KVM で起動を確認して(`make test`)、`make release` のファイルを非公開リポジトリ TechnoTUT/utone-linux-releases のリリースに添付します。シークレット `RELEASES_TOKEN`(そのリポジトリだけに "Contents: read and write" を許可した fine-grained personal access token)が必要です。ビルドに関わる変更の PR では、公開せずにビルドとテストだけを行います。

手元でリリースのファイルを作るには、`make build` のあと `make release` を実行します。`out/release` にできます。

### アプリを更新する

アプリは `apps/` のサブモジュールです。コミットを変えてビルドすると、そのアプリだけビルドし直します。

```bash
git -C apps/moip-toolkit pull origin main
git submodule update --init --recursive
git add apps/moip-toolkit
make build
```

### 構成

```
Makefile               ビルドの入口(すべてコンテナ内で実行)
build/
  Containerfile        ビルド環境(Rust・Go・Node.js、mmdebstrap など)
  build-apps.sh        アプリのビルドと NDI ランタイムの取得 → out/apps
  build-image.sh       ルートファイルシステムの作成とイメージの組み立て
  customize.sh         ルートファイルシステムの設定(ユーザー、サービス等)
  packages.list        インストールする Debian パッケージ
rootfs/                ルートファイルシステムに入れるファイル(サービス、utone-init 等)
initramfs/             ISO の起動に使う initramfs の設定
apps/                  moip-toolkit、booth-display、dmxctl(サブモジュール)
```

起動の流れ: systemd-boot → カーネル + initramfs → `utone-init`(`/data` と overlay の準備) → systemd。
