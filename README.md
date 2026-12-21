# Pomodoro

[Download Pomodoro for macOS](https://github.com/pranitmalhotra/pomodoro/releases/latest/download/Pomodoro-macOS.zip) or [build it from source](#build). Pomodoro runs on Apple silicon and Intel Macs with macOS 14 or later. Unzip the download and drag `Pomodoro.app` into Applications. The app has an ad hoc signature. macOS may ask for approval to open it, and managed Macs may require IT approval. [Apple’s guide to opening downloaded apps](https://support.apple.com/en-us/102445)

The floating timer starts in the upper-right corner. Drag its top bar to move it and its bottom-left handle to resize it. Pomodoro remembers the position and size. The Mac menu bar shows the countdown in `MM:SS` even with the window hidden. It shows `25:00` when ready. Click the countdown to show or hide the window or quit Pomodoro.

To launch Pomodoro when you sign in to your Mac, install the app in Applications, click the countdown, and select **Open at Login**. If macOS asks for approval, enable Pomodoro in **System Settings → General → Login Items**. Select **Open at Login** again to turn it off.

Select **Start focus** to start alternating 25 minutes of focus with 5 minutes of break. The timer starts each phase automatically until you select **Stop timer**. If you stop during focus, the session log records the elapsed focus time to the second. Use the list button to see your focus sessions.

To remove a session, click the trash button beside it in the session log, then choose **Delete**.

Type a name in the **Project** field to tag a focus session. Use the arrow beside the field to reuse a recent tag. The selected tag carries over to the next focus session until you change or clear it. Changing it during focus updates the tag for that session. Each logged session keeps its saved tag.

## Android alerts

1. Install [ntfy from Google Play](https://play.google.com/store/apps/details?id=io.heckel.ntfy) and allow notifications.
2. Click the bell on the Mac timer and scan the QR code with your phone. If your scanner can’t open the link, add the displayed topic manually in ntfy.
3. Click **Send test**. Once the test arrives, enable **Alert me at the end of breaks**. Enable **Instant delivery** for the subscription in ntfy so Android can notify you with the screen off.

For a sound, open **ntfy → Settings → Channel settings** on Android, select the default-priority channel, and choose a **Sound**. Use **Send test** in Pomodoro to check it. Pair each Mac separately using its bell menu. [ntfy’s Android notification guide](https://docs.ntfy.sh/subscribe/phone/#message-priority)

At the start of each focus block, Pomodoro schedules the Android alert for the end of that round's break. Wait for **Android alert scheduled** before closing the lid or turning off your Mac. The relay can deliver that round’s alert while the Mac is off. Pomodoro catches up from the saved timer when you reopen it and queues the current round’s alert if the break is still ahead.

After clicking **Stop timer**, keep the Mac online until **Canceling Android alert…** clears. ntfy hosts the alerts on a randomly generated topic. Anyone with the topic name can access it, so keep it to yourself.

## Build

On macOS 14 or later with the Xcode Command Line Tools installed, run `bash build.sh` to create `.build/Pomodoro.app` for your Mac, or `bash build.sh --universal` to build for both Mac architectures.
