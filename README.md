# WorkTracker

A black-and-white notebook for macOS 14 or later. Organize tasks in tabs, add nested checklists, and cross off finished work without moving it. The window fits more items into columns as you resize it.

## Install on another Mac

1. Sign in to GitHub with an account that has access to this repository.
2. Open the [latest release](https://github.com/aadarshnaik/WorkTracker/releases/latest) and download the universal macOS ZIP under **Assets**.
3. Unzip it, drag **WorkTracker.app** into **Applications**, and open it.

The universal app includes Apple silicon and Intel builds. It is signed locally and has no Apple notarization. If macOS blocks the downloaded app, you can build from source below.

## Use the notebook

- Enter a task and press Return. Click the plus beside a task to add a subtask.
- Use the checkbox to complete or reopen a branch. Completing the last child completes its parent.
- Click **New tab** for a separate list. The menu beside it lets you rename or delete the selected tab.
- Use the expand button or Control-Command-F to fill the screen. Press Escape to return. Read down each column before moving right. Hover over a shortened title to read the full text.
- Closing the window leaves the app running. Click the menu bar checklist to reopen it. Command-Q quits.

## Local data

Each Mac has its own list. GitHub does not sync tasks. To move your lists, quit WorkTracker on both Macs. In Finder, choose **Go → Go to Folder** and enter `~/Library/Application Support/WorkTracker/`. Copy `board.json` privately to the same folder on the other Mac, creating the folder if needed. Back up any existing destination file first. Replacing it replaces all lists on that Mac.

## Build from source

Use a Mac with Swift 6 and macOS Command Line Tools. From the repository folder, run

```sh
bash build.sh
open WorkTracker.app
```

Run `bash release.sh` to test the model and layout, build both architectures, and create a ZIP and SHA-256 checksum in `dist/`.
