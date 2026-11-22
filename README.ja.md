# utone-linux

[English](README.md) | 日本語

このリポジトリは、学内DJイベント "The Utopia Tone" のエッジデバイスを容易に動作させるためのDebian Live環境を提供します。[moip-toolkit](https://github.com/TechnoTUT/moip-toolkit)(NDI送受信とデジタルサイネージ)、[booth-display](https://github.com/TechnoTUT/booth-display)(ブースディスプレイのコントローラ)、[dmxctl](https://github.com/TechnoTUT/dmxctl)(DMX照明コントローラ)を含みます。  

> [!IMPORTANT]
> このリポジトリのソースは公開していますが、**ビルドしたイメージは公開していません**。イメージには、ビルド時に NDI のサイトから取得する NDI ランタイム(NDI SDK のライセンスでは再配布できません)が入っているためです(2026-11-22 より前に作ったイメージには、GPL の Ableton Link を静的にリンクした版の dmxctl も入っています)。イメージは非公開リポジトリ TechnoTUT/utone-linux-releases に置いています。公開したり、公開のレジストリに置いたりしないでください。  

## 使い方
[Releases](https://github.com/TechnoTUT/utone-linux/releases)(メンバーのみ)からイメージをダウンロードするか、[ビルド方法](#ビルド方法)の手順でビルドし、DVDまたはUSBメモリに書き込みます。USBメモリに書き込む場合は、[Rufus](https://rufus.ie/)等のツールを使用します。  
再起動しても設定が保持されるようにするには、Rufusの設定で保存領域のサイズを指定します。1GB程度で十分です。NDI送信やサイネージの設定を行う場合には、保存領域の設定を推奨します。

完成したDVDまたはUSBメモリをPCに挿入し、電源を投入するとLive環境が起動します。

### NDI受信
NDI信号を受信するには、以下のコマンドを実行します:  
```bash
nrx
```

接続先を設定して自動起動を有効にするには、ホームディレクトリの `.config/systemd/user/nrx.service` を編集します: 

```bash
vim ~/.config/systemd/user/nrx.service
systemctl --user enable --now nrx.service
```

`nrx` は初期設定でKMS/DRMを使用し、デスクトップのコンポジタを経由せずにディスプレイへ直接出力して遅延を最小にします。デスクトップセッション上に表示する場合は、コメントアウトされている `--video-driver auto` 付きの `ExecStart` を使用します。ソースを指定して手動で実行するには:  
```bash
nrx -s "<NDIソース名>"
```
- 対象のディスプレイでデスクトップセッションが動作していない必要があります(コンソール / TTY の状態)。`sudo systemctl set-default multi-user.target` でGUIなしで起動するようになります。
- Liveユーザーは `video` と `input` グループに所属しています。他のユーザーでは `sudo usermod -aG video,input $USER` を実行します。
- 出力は常に全画面になります。デスクトップセッションが画面を使っている場合は、デスクトップ上のウィンドウ表示に切り替わります。

### NDI送信
キャプチャーボードからNDI信号を送信するには、以下のコマンドを実行します:  
```bash
ntx
```
NDI信号を `<HOSTNAME> (TX)` として送信します。

送信名や解像度、フレームレートなどの引数を変更し自動起動を有効にする場合は、ホームディレクトリの `.config/systemd/user/ntx.service` を編集し、サービスを起動します。引数の一覧は、`ntx --help`で確認できます。  
```bash
vim ~/.config/systemd/user/ntx.service
systemctl --user enable --now ntx.service
```
ホスト名は起動時に、`utone-` に MAC アドレスの下位 6 桁(16 進)を付けた名前(例: `utone-a1b2c3`)になります。台ごとに一意なホスト名と NDI の送信名になります。好きな名前にするには、ブートオプションに `hostname=<名前>` を追加します。手動で設定した名前もそのまま使われます。置き換えられるのは `debian` と `utone-xxxxxx` の形の名前だけなので、永続ストレージ付きの USB メモリを別の PC に挿すと、その PC の名前になります。`sudo hostnamectl set-hostname <新しいホスト名>` は、次の再起動までの間だけ有効です。

### サイネージ
サイネージ機能は moip-toolkit が提供します。Web UIのサービスを起動し、ブラウザから画像をアップロードすると、接続されたディスプレイに全画面で表示されます。  
```bash
systemctl --user enable --now nweb.service
```
ブラウザで `http://<IPアドレス>:8000/` を開きます(IPアドレスはログイン時に表示されます)。再起動後も設定を保持するには、保存領域を使用します。  

コマンドラインから直接画像を表示することもできます。  
```bash
moip signage /path/to/image.png
```
`--framebuffer` を付けると、GPUを使わずにLinuxフレームバッファ(`/dev/fb0`)に直接描画します(Liveユーザーは `video` グループに所属しています)。  
詳細は [moip-toolkit の README](https://github.com/TechnoTUT/moip-toolkit) を参照してください。

### ブースディスプレイ
[booth-display](https://github.com/TechnoTUT/booth-display) のコントローラは、テストパターン、動画ファイル、NDIソースをタイル状に並べたブースディスプレイへ配信します。以下のコマンドで起動します:  
```bash
bth
```
自動起動を有効にするには、サービスを有効化します:  
```bash
systemctl --user enable --now booth.service
```
ブラウザで `http://<IPアドレス>:8080/` を開くとWeb GUIを利用できます。各ディスプレイの宛先やクロップ位置は `/opt/booth-display/config.yaml` で設定します。  

NDI入力には、公式NDI SDK for LinuxのNDIランタイム(`libndi.so.6`)を使用します。ISOのビルド時にSDKをダウンロードし、ライセンスに自動で同意して `/usr/local/lib` にランタイムをインストールします。ビルドする前にNDI SDKのライセンスを確認してください。  
詳細は [booth-display の README](https://github.com/TechnoTUT/booth-display) を参照してください。

### DMX照明
[dmxctl](https://github.com/TechnoTUT/dmxctl) は、デスクトップ環境なしで画面に直接(KMS/DRM)表示する `dmxctl-kmsdrm` として入っています。コンソール(TTY)またはSSHから起動すると、接続したディスプレイに全画面で表示されます:  
```bash
dmxctl-kmsdrm kmsdrm
```
自動起動を有効にするには、サービスを有効化します:  
```bash
systemctl --user enable --now dmxctl.service
```
- 終了は Ctrl+Q または「ファイル」→「終了」。止まる前に安全な値(レーザーOFF・明るさ0)を送ります
- 他のアプリ(`nrx` など)が画面を使っている間は起動できません
- Live環境のユーザーは `video`・`input`・`dialout` グループに入っているので、画面・キーボード/マウス・USB-DMX(`/dev/ttyUSB0`)は追加の設定なしで使えます
- 設定は `~/.config/dmxctl/` に保存されます。再起動後も残すには保存領域を使ってください
- 表示の拡大率は `DMXCTL_SCALE=1.5 dmxctl-kmsdrm kmsdrm` のように指定します

詳細は [dmxctl の README](https://github.com/TechnoTUT/dmxctl) を参照してください。

## ビルド方法
### Dev Containerを使用する場合 (推奨)
VS Code と Dev Containers 拡張機能を使用することで、ホスト環境を汚さずにビルド環境を構築できます（Docker または Podman が必要です）。

1. VS Code でこのリポジトリを開きます。
2. ポップアップまたはコマンドパレットからコンテナ内で再度開きます。
3. コンテナ内ターミナルで以下を実行します:
   ```bash
   make build
   ```
   クリーンアップする場合:
   ```bash
   make clean
   ```

### 通常のDebian / WSL2環境を使用する場合
ビルドにはDebian環境が必要です。Windowsを使用している場合は、WSL2を利用することで簡単にDebian環境を構築できます。  
```pwsh
wsl --update
wsl --list --online
wsl --install -d Debian
```

Debian環境で`live-build`と`make`をインストールします。
```bash
sudo apt update
sudo apt install live-build make
```
このリポジトリを`--recursive`オプションを付けてクローンします。
```bash
git clone https://github.com/TechnoTUT/utone-linux.git --recursive
cd utone-linux
```
`make` を使って ISO イメージをビルドします。
```bash
make build
```
ビルドが完了すると、`work` ディレクトリ内に `utone-linux-amd64.hybrid.iso` が生成されます。  
ビルドをやり直す場合やクリーンアップを行う場合は、`make clean` を実行します。
```bash
make clean
```

### 仮想マシン用のディスクイメージ (qcow2)
ISO はハイブリッドイメージなので、ディスクとしても起動できます。仮想マシン (QEMU/KVM、KubeVirt) で使うときは、qcow2 に変換します (`qemu-utils` が必要です。Dev Container には入っています)。
```bash
make qcow2
```
`work` ディレクトリ内に `utone-linux-amd64.qcow2` が生成されます。ISO と同じように、BIOS でブートメニューから起動します。ライブシステムと同じ読み取り専用のイメージなので、変更は終了時に失われ、永続ストレージもありません。
```bash
qemu-system-x86_64 -enable-kvm -m 3072 -smp 2 \
  -drive file=work/utone-linux-amd64.qcow2,if=virtio,format=qcow2,readonly=on \
  -netdev user,id=n0 -device virtio-net-pci,netdev=n0
```
KubeVirt では、ファイルをコンテナイメージ (containerDisk) に入れて、`containerDisk` のボリュームとして使います。
```bash
printf 'FROM scratch\nADD --chown=107:107 utone-linux-amd64.qcow2 /disk/\n' | podman build -t <registry>/utone-linux-disk -f - work
```
イメージには再配布できない NDI のランタイムが入っているので、このファイルと、これから作ったコンテナイメージは、組織の外に出さないでください。

## ライセンス
このリポジトリのファイルは[MITライセンス](LICENSE)で公開しています。[moip-toolkit](https://github.com/TechnoTUT/moip-toolkit)と[booth-display](https://github.com/TechnoTUT/booth-display)もMITライセンスです。  

ビルドしたISOイメージには、ほかのライセンスのソフトウェアも含まれます:  
- [dmxctl](https://github.com/TechnoTUT/dmxctl) にはまだライセンスのファイルがありません。そのソースはイメージ内の `/opt/dmxctl` に入っています。ここで固定している版は [Ableton Link](https://github.com/Ableton/link)(GPLv2以降)を含まず、TCP で Carabiner に接続します(Carabiner はイメージに入っていません)。dmxctl にライセンスができるまでは、イメージを他者に配布しないでください。
- NDI SDK for LinuxのNDIランタイムにはNDI SDKのライセンスが適用されます。NDI®はVizrt NDI ABの登録商標です
- Debianからインストールされるパッケージはそれぞれのライセンスに従います(イメージ内の `/usr/share/doc/*/copyright` を参照)
