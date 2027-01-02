// The Markdown page includes the initial view for readers without JavaScript.
const tourCopy = {
  "en": {
    "nav": "Cove",
    "lead": "Screenly records and edits video. Cove runs the optional AI models on your Mac.",
    "more": "See how they work together \u2192",
    "tour": "Explore the Mac app",
    "tabs": [
      "Record",
      "Style",
      "Captions",
      "AI Notes"
    ],
    "panels": [
      [
        "Get ready to record",
        "Choose a display, window or area. Check the preview, available disk space and permissions, then test the microphone and select a camera.",
        "Read a script from the floating teleprompter. Record the cursor separately so you can smooth its motion, highlight clicks or hide it later."
      ],
      [
        "Plan the next close-up",
        "Choose Plan camera moves in Studio AI to turn clicks, focus changes and screen activity into zoom keyframes. Drag a point to keep it when you replan.",
        "With Cove, use nearby captions to choose when to zoom and how long to hold. Manual keyframes also work on imported clips."
      ],
      [
        "Teach Screenly a product name",
        "Save a preferred spelling and common mistakes in Terms and pronunciation. Correct existing captions or apply the terms during your next transcription.",
        "For example, display \u201cScreenly\u201d in captions and use \u201cScreen lee\u201d for new Cove narration. Regenerate existing clips to hear the change."
      ],
      [
        "Publish chapters that match the edit",
        "After reviewing cuts, ask a local Cove chat model for a title, a short description and chapter headings. Screenly uses the retained captions and their edited times.",
        "Copy the chapters as Markdown. You can also draft a social post, write a guide or generate a cover with a local image model. Screenly never posts for you."
      ]
    ],
    "demo": "Try a 36-second edit",
    "demoLead": "Select a line to restore it, then select it again to cut it. Watch how each decision changes the length of this sample recording.",
    "rows": [
      "False start",
      "Repeat",
      "Filler"
    ],
    "quotes": [
      "Let me start that again.",
      "A curve can change the rhythm.",
      "So, um, yeah."
    ],
    "summary": [
      "Original",
      "Edited",
      "Removed"
    ],
    "hint": "In AI Cut, choose Compare this cut. Listen to the same passage with and without the suggested cut in a separate player. All other edits stay in place. In Transcript you can fine-tune the timing of a single word.",
    "exports": "What you can export",
    "formats": [
      "Queue H.264 or HEVC video with mixed audio and visible captions. Choose up to 60 fps and a maximum long edge of 3,840 pixels.",
      "A silent loop for an issue or a short demo. Trim to 30 seconds or less. Up to 720 pixels on the long edge at 10 fps.",
      "A separate subtitle file with timings adjusted to the edited video. Generate and review captions first.",
      "A single document with step numbers, timestamps, instructions and marked screenshots.",
      "A README with relative image links. Move the entire folder together to keep the screenshots in place.",
      "Open the file directly in a browser to follow clickable hotspots, choose a path or play all the steps offline. Static previews may show only the first step."
    ],
    "cove": "How Screenly works with Cove",
    "overview": "Screenly is a standalone, open-source Mac app. Record, edit and export all three tutorial formats without installing Cove or creating an account.",
    "relation": "Cove is a separate Mac app from the same team, available at hicove.io. It manages local AI models. Through the Cove SDK, Screenly can turn a silent recording into instructions, captions, camera moves and narration. Voice synthesis, image understanding and word timing require compatible models and Desktop apps permissions in Cove.",
    "pair": [
      [
        "Install models",
        "Open Cove on this Mac. Under On this Mac, install a transcription model for captions and a chat model for edits and notes."
      ],
      [
        "Create a code",
        "In Cove, open Settings \u2192 General \u2192 Desktop apps. Name the connection Screenly, enable Audio transcription and any other tools you need, then create a code."
      ],
      [
        "Connect Screenly",
        "Enter the code in Connect Cove within five minutes. Keep Cove running. A compatible build can dub English, Chinese and Japanese with installed voices. Word timing requires macOS 26 and an installed speech language."
      ]
    ],
    "coveLinks": [
      "Get Cove at hicove.io \u2197",
      "Explore the Cove SDK \u2197"
    ],
    "dataTitle": "Where your files go",
    "dataText": "Recordings stay in ~/Movies/Screenly. Unencrypted projects, history and narration are stored under ~/Library/Application Support/Screenly. Cached transcripts and waveforms live in ~/Library/Caches/Screenly. Removing the app leaves these files in place.",
    "downloadEnd": "Download Screenly for Mac",
    "guideScreens": [
      [
        "Interactive demo",
        "Link the first screenshot to the next step or let viewers skip straight to export."
      ],
      [
        "Illustrated guide",
        "Adjust a screenshot and its instruction in the illustrated guide editor."
      ],
      [
        "After recording",
        "Choose a video tutorial, an illustrated guide or an interactive demo after recording."
      ]
    ]
  },
  "zh-Hans": {
    "nav": "Cove",
    "lead": "Screenly \u8d1f\u8d23\u5f55\u5236\u4e0e\u526a\u8f91\uff0c\u9009\u7528 AI \u529f\u80fd\u65f6\uff0c\u7531\u672c\u673a\u7684 Cove \u8fd0\u884c\u6a21\u578b\u3002",
    "more": "\u4e86\u89e3\u5b83\u4eec\u5982\u4f55\u914d\u5408 \u2192",
    "tour": "\u770b\u770b Mac \u4e0a\u7684\u64cd\u4f5c\u754c\u9762",
    "tabs": [
      "\u5f55\u5236",
      "\u6837\u5f0f",
      "\u5b57\u5e55",
      "AI \u7b14\u8bb0"
    ],
    "panels": [
      [
        "\u5f55\u5236\u524d\u5148\u68c0\u67e5",
        "\u9009\u62e9\u5c4f\u5e55\u3001\u7a97\u53e3\u6216\u533a\u57df\uff0c\u68c0\u67e5\u9884\u89c8\u3001\u78c1\u76d8\u7a7a\u95f4\u548c\u6743\u9650\uff0c\u518d\u6d4b\u8bd5\u9ea6\u514b\u98ce\u3001\u9009\u62e9\u6444\u50cf\u5934\u3002",
        "\u53ef\u4ee5\u8ddf\u7740\u60ac\u6d6e\u63d0\u8bcd\u5668\u8bb2\u89e3\u3002\u5355\u72ec\u8bb0\u5f55\u5149\u6807\u540e\uff0c\u526a\u8f91\u65f6\u8fd8\u80fd\u5e73\u6ed1\u79fb\u52a8\u8f68\u8ff9\u3001\u7a81\u51fa\u70b9\u51fb\u6216\u9690\u85cf\u6307\u9488\u3002"
      ],
      [
        "\u628a\u955c\u5934\u5bf9\u51c6\u5173\u952e\u64cd\u4f5c",
        "\u5728\u201cAI \u5de5\u4f5c\u5ba4\u201d\u4e2d\u9009\u62e9\u201c\u751f\u6210\u8fd0\u955c\u201d\uff0c\u6839\u636e\u70b9\u51fb\u3001\u7126\u70b9\u53d8\u5316\u548c\u753b\u9762\u6d3b\u52a8\u521b\u5efa\u7f29\u653e\u5173\u952e\u5e27\u3002\u62d6\u52a8\u5173\u952e\u5e27\u5373\u53ef\u5728\u91cd\u65b0\u751f\u6210\u65f6\u4fdd\u7559\u5b83\u3002",
        "\u8fd8\u53ef\u4ee5\u8ba9 Cove \u7ed3\u5408\u9644\u8fd1\u7684\u5b57\u5e55\u51b3\u5b9a\u4f55\u65f6\u653e\u5927\u3001\u505c\u7559\u591a\u4e45\u3002\u5bfc\u5165\u7684\u89c6\u9891\u4e5f\u53ef\u4ee5\u624b\u52a8\u6dfb\u52a0\u5173\u952e\u5e27\u3002"
      ],
      [
        "\u8ba9\u4ea7\u54c1\u540d\u5199\u5f97\u5bf9\u3001\u8bfb\u5f97\u51c6",
        "\u5728\u201c\u672f\u8bed\u548c\u53d1\u97f3\u201d\u4e2d\u4fdd\u5b58\u6807\u51c6\u5199\u6cd5\u548c\u5e38\u89c1\u8bc6\u522b\u9519\u8bef\u3002\u4e00\u952e\u66f4\u6b63\u73b0\u6709\u5b57\u5e55\uff0c\u6216\u5728\u4e0b\u4e00\u6b21\u8f6c\u5199\u65f6\u81ea\u52a8\u5e94\u7528\u3002",
        "\u4f8b\u5982\uff0c\u5b57\u5e55\u91cc\u663e\u793a\u201cScreenly\u201d\uff0c\u65b0\u751f\u6210\u7684 Cove \u914d\u97f3\u5219\u6309\u201cScreen lee\u201d\u6717\u8bfb\u3002\u5df2\u6709\u914d\u97f3\u9700\u8981\u91cd\u65b0\u751f\u6210\u624d\u4f1a\u751f\u6548\u3002"
      ],
      [
        "\u8ba9\u7ae0\u8282\u65f6\u95f4\u5bf9\u5e94\u6700\u7ec8\u6210\u7247",
        "\u786e\u8ba4\u526a\u8f91\u540e\uff0c\u4f7f\u7528 Cove \u7684\u672c\u5730\u5bf9\u8bdd\u6a21\u578b\u751f\u6210\u6807\u9898\u3001\u7b80\u4ecb\u548c\u7ae0\u8282\u3002Screenly \u53ea\u91c7\u7528\u4fdd\u7559\u4e0b\u6765\u7684\u5b57\u5e55\uff0c\u5e76\u6309\u526a\u8f91\u540e\u7684\u65f6\u95f4\u6807\u8bb0\u7ae0\u8282\u3002",
        "\u5c06\u7ae0\u8282\u590d\u5236\u4e3a Markdown\uff0c\u4e5f\u53ef\u4ee5\u8d77\u8349\u793e\u4ea4\u5a92\u4f53\u6587\u6848\u3001\u64b0\u5199\u4f7f\u7528\u6307\u5357\uff0c\u6216\u901a\u8fc7\u672c\u5730\u56fe\u50cf\u6a21\u578b\u751f\u6210\u5c01\u9762\u3002Screenly \u4e0d\u4f1a\u81ea\u52a8\u53d1\u5e03\u3002"
      ]
    ],
    "demo": "\u8bd5\u526a\u4e00\u6bb5 36 \u79d2\u7684\u5f55\u5c4f",
    "demoLead": "\u70b9\u51fb\u4e00\u53e5\u8bdd\u5c06\u5b83\u6062\u590d\uff0c\u518d\u70b9\u4e00\u6b21\u5c31\u4f1a\u526a\u6389\u3002\u8bd5\u8bd5\u770b\u6bcf\u6b21\u64cd\u4f5c\u4f1a\u8ba9\u8fd9\u6bb5\u6837\u4f8b\u89c6\u9891\u7684\u65f6\u957f\u53d8\u5316\u591a\u5c11\u3002",
    "rows": [
      "\u53e3\u8bef",
      "\u91cd\u590d",
      "\u5e9f\u8bdd"
    ],
    "quotes": [
      "\u6211\u91cd\u65b0\u8bf4\u4e00\u904d\u3002",
      "\u4e00\u6761\u66f2\u7ebf\u5c31\u80fd\u6539\u53d8\u8282\u594f\u3002",
      "\u90a3\u4e2a\uff0c\u55ef\uff0c\u5c31\u662f\u2026\u2026"
    ],
    "summary": [
      "\u539f\u7247",
      "\u6210\u7247",
      "\u5df2\u526a\u6389"
    ],
    "hint": "\u5728\u201cAI \u526a\u8f91\u201d\u4e2d\u9009\u62e9\u201c\u5bf9\u6bd4\u8fd9\u5904\u526a\u8f91\u201d\uff0c\u5373\u53ef\u7528\u72ec\u7acb\u64ad\u653e\u5668\u8bd5\u542c\u540c\u4e00\u6bb5\u8bdd\u526a\u8f91\u524d\u540e\u7684\u6548\u679c\u3002\u5176\u4ed6\u526a\u8f91\u4fdd\u6301\u4e0d\u53d8\u3002\u5982\u9700\u5fae\u8c03\u5355\u4e2a\u8bcd\u7684\u8d77\u6b62\u65f6\u95f4\uff0c\u8bf7\u6253\u5f00\u201c\u6587\u5b57\u526a\u8f91\u201d\u3002",
    "exports": "\u6309\u7528\u9014\u9009\u62e9\u5bfc\u51fa\u683c\u5f0f",
    "formats": [
      "\u53ef\u6392\u961f\u5bfc\u51fa\u5e26\u6df7\u97f3\u548c\u53ef\u89c1\u5b57\u5e55\u7684 H.264 \u6216 HEVC \u89c6\u9891\u3002\u6700\u9ad8 60 fps\uff0c\u957f\u8fb9\u6700\u591a 3,840 \u50cf\u7d20\u3002",
      "\u9002\u5408\u95ee\u9898\u53cd\u9988\u6216\u7b80\u77ed\u6f14\u793a\u7684\u65e0\u58f0\u5faa\u73af\u52a8\u56fe\u3002\u5148\u88c1\u81f3 30 \u79d2\u4ee5\u5185\uff0c\u957f\u8fb9\u6700\u591a 720 \u50cf\u7d20\uff0c\u6bcf\u79d2 10 \u5e27\u3002",
      "\u5355\u72ec\u4fdd\u5b58\u5b57\u5e55\u6587\u4ef6\uff0c\u65f6\u95f4\u6233\u4f1a\u8ddf\u968f\u6210\u7247\u91cd\u65b0\u8ba1\u7b97\u3002\u5bfc\u51fa\u524d\u9700\u5148\u751f\u6210\u5e76\u6821\u5bf9\u5b57\u5e55\u3002",
      "\u5c06\u6b65\u9aa4\u7f16\u53f7\u3001\u65f6\u95f4\u6233\u3001\u64cd\u4f5c\u8bf4\u660e\u548c\u6807\u6ce8\u622a\u56fe\u653e\u5728\u4e00\u4efd\u6587\u6863\u4e2d\u3002",
      "README \u901a\u8fc7\u76f8\u5bf9\u8def\u5f84\u5f15\u7528\u622a\u56fe\u3002\u8bf7\u8fde\u540c\u56fe\u7247\u4e00\u8d77\u79fb\u52a8\u6574\u4e2a\u6587\u4ef6\u5939\u3002",
      "\u7528\u6d4f\u89c8\u5668\u76f4\u63a5\u6253\u5f00\u6587\u4ef6\uff0c\u5373\u53ef\u79bb\u7ebf\u70b9\u51fb\u70ed\u70b9\u3001\u9009\u62e9\u5206\u652f\u6216\u81ea\u52a8\u64ad\u653e\u3002\u9759\u6001\u9884\u89c8\u53ef\u80fd\u53ea\u663e\u793a\u7b2c\u4e00\u6b65\u3002"
    ],
    "cove": "Screenly \u548c Cove \u662f\u4ec0\u4e48\u5173\u7cfb\uff1f",
    "overview": "Screenly \u662f\u72ec\u7acb\u7684\u5f00\u6e90 Mac \u5e94\u7528\u3002\u4e0d\u9700\u8981\u6ce8\u518c\u8d26\u53f7\u6216\u5b89\u88c5 Cove\uff0c\u5c31\u80fd\u5f55\u5236\u3001\u7f16\u8f91\u5e76\u5bfc\u51fa\u4e09\u79cd\u6559\u7a0b\u3002",
    "relation": "Cove \u662f\u540c\u4e00\u56e2\u961f\u5f00\u53d1\u7684\u53e6\u4e00\u6b3e Mac \u5e94\u7528\uff0c\u5b98\u7f51\u4e3a hicove.io\uff0c\u8d1f\u8d23\u7ba1\u7406\u672c\u5730 AI \u6a21\u578b\u3002Screenly \u901a\u8fc7 Cove SDK \u5c06\u65e0\u58f0\u6f14\u793a\u8f6c\u4e3a\u6b65\u9aa4\u3001\u5b57\u5e55\u3001\u955c\u5934\u8fd0\u52a8\u548c\u65c1\u767d\u3002\u8bed\u97f3\u5408\u6210\u3001\u89c6\u89c9\u7406\u89e3\u548c\u9010\u8bcd\u65f6\u95f4\u6233\u9700\u8981\u76f8\u5173\u6a21\u578b\u4ee5\u53ca Cove \u7684\u684c\u9762\u5e94\u7528\u6743\u9650\u652f\u6301\u3002",
    "pair": [
      [
        "\u5b89\u88c5\u672c\u5730\u6a21\u578b",
        "\u5728\u540c\u4e00\u53f0 Mac \u4e0a\u6253\u5f00 Cove\uff0c\u8fdb\u5165\u300c\u5728\u8fd9\u53f0 Mac \u4e0a\u300d\uff0c\u5b89\u88c5\u7528\u4e8e\u5b57\u5e55\u7684\u8bed\u97f3\u8f6c\u5199\u6a21\u578b\u548c\u7528\u4e8e\u526a\u8f91\u3001\u7b14\u8bb0\u7684\u5bf9\u8bdd\u6a21\u578b\u3002"
      ],
      [
        "\u751f\u6210\u914d\u5bf9\u7801",
        "\u5728 Cove \u7684\u201c\u8bbe\u7f6e \u2192 \u901a\u7528 \u2192 \u684c\u9762\u5e94\u7528\u201d\u4e2d\u5c06\u8fde\u63a5\u547d\u540d\u4e3a Screenly\uff0c\u52fe\u9009\u97f3\u9891\u8f6c\u5199\u53ca\u5176\u4ed6\u9700\u8981\u7684\u529f\u80fd\uff0c\u518d\u521b\u5efa\u914d\u5bf9\u7801\u3002"
      ],
      [
        "\u8fde\u63a5 Screenly",
        "\u5728 Screenly \u4e2d\u70b9\u51fb\u201c\u8fde\u63a5 Cove\u201d\uff0c\u4e94\u5206\u949f\u5185\u8f93\u5165\u914d\u5bf9\u7801\uff0c\u4fdd\u6301 Cove \u8fd0\u884c\u3002\u517c\u5bb9\u7248\u672c\u53ef\u7528\u672c\u5730\u8bed\u97f3\u6a21\u578b\u5408\u6210\u4e2d\u3001\u82f1\u3001\u65e5\u914d\u97f3\u3002\u8bcd\u7ea7\u65f6\u95f4\u6233\u9700 macOS 26 \u548c\u5df2\u5b89\u88c5\u7684\u8bed\u97f3\u8bed\u8a00\u5305\u3002"
      ]
    ],
    "coveLinks": [
      "\u524d\u5f80 hicove.io \u4e0b\u8f7d Cove \u2197",
      "\u67e5\u770b Cove SDK \u2197"
    ],
    "dataTitle": "\u5f55\u5236\u6587\u4ef6\u4fdd\u5b58\u5728\u54ea\u91cc\uff1f",
    "dataText": "\u5f55\u5c4f\u4fdd\u5b58\u5728 ~/Movies/Screenly\uff0c\u672a\u52a0\u5bc6\u7684\u9879\u76ee\u3001\u5386\u53f2\u7248\u672c\u548c\u914d\u97f3\u4f4d\u4e8e ~/Library/Application Support/Screenly\uff0c\u8f6c\u5199\u548c\u6ce2\u5f62\u7f13\u5b58\u4f4d\u4e8e ~/Library/Caches/Screenly\u3002\u5378\u8f7d\u5e94\u7528\u540e\uff0c\u8fd9\u4e9b\u6587\u4ef6\u4ecd\u4f1a\u4fdd\u7559\u3002",
    "downloadEnd": "\u4e0b\u8f7d Mac \u7248 Screenly",
    "guideScreens": [
      [
        "\u4ea4\u4e92\u6f14\u793a",
        "\u5c06\u622a\u56fe\u4e0a\u7684\u70ed\u70b9\u5206\u522b\u6307\u5411\u4e0b\u4e00\u6b65\u548c\u6700\u540e\u4e00\u6b65\u3002"
      ],
      [
        "\u56fe\u6587\u6559\u7a0b",
        "\u4e3a\u64cd\u4f5c\u6b65\u9aa4\u9009\u62e9\u753b\u9762\u5e76\u6dfb\u52a0\u6807\u6ce8\u548c\u8bf4\u660e\u3002"
      ],
      [
        "\u5f55\u5236\u5b8c\u6210",
        "\u5f55\u5236\u540e\u9009\u62e9\u89c6\u9891\u6559\u7a0b\u3001\u56fe\u6587\u6559\u7a0b\u6216\u4ea4\u4e92\u6f14\u793a\u3002"
      ]
    ]
  },
  "ja": {
    "nav": "Cove",
    "lead": "\u9332\u753b\u3068\u7de8\u96c6\u306f Screenly \u3067\u3002AI \u6a5f\u80fd\u3092\u4f7f\u3046\u3068\u304d\u306f\u3001\u540c\u3058 Mac \u4e0a\u306e Cove \u304c\u30e2\u30c7\u30eb\u3092\u5b9f\u884c\u3057\u307e\u3059\u3002",
    "more": "\u9023\u643a\u306e\u4ed5\u7d44\u307f\u3092\u898b\u308b \u2192",
    "tour": "Mac \u30a2\u30d7\u30ea\u306e\u64cd\u4f5c\u753b\u9762",
    "tabs": [
      "\u53ce\u9332",
      "\u30b9\u30bf\u30a4\u30eb",
      "\u5b57\u5e55",
      "AI \u30ce\u30fc\u30c8"
    ],
    "panels": [
      [
        "\u53ce\u9332\u524d\u306e\u30c1\u30a7\u30c3\u30af",
        "\u30c7\u30a3\u30b9\u30d7\u30ec\u30a4\u3001\u30a6\u30a4\u30f3\u30c9\u30a6\u3001\u7bc4\u56f2\u3092\u9078\u629e\u3057\u307e\u3059\u3002\u30d7\u30ec\u30d3\u30e5\u30fc\u3001\u7a7a\u304d\u5bb9\u91cf\u3001\u6a29\u9650\u3092\u78ba\u8a8d\u3057\u3001\u30de\u30a4\u30af\u3092\u30c6\u30b9\u30c8\u3057\u3066\u30ab\u30e1\u30e9\u3092\u9078\u3073\u307e\u3059\u3002",
        "\u30d5\u30ed\u30fc\u30c6\u30a3\u30f3\u30b0\u8868\u793a\u306e\u30d7\u30ed\u30f3\u30d7\u30bf\u30fc\u3067\u539f\u7a3f\u3092\u8aad\u3081\u307e\u3059\u3002\u30ab\u30fc\u30bd\u30eb\u3092\u500b\u5225\u306b\u8a18\u9332\u3059\u308b\u3068\u3001\u52d5\u304d\u306e\u88dc\u6b63\u3001\u30af\u30ea\u30c3\u30af\u306e\u5f37\u8abf\u3001\u975e\u8868\u793a\u3092\u5f8c\u304b\u3089\u9078\u3079\u307e\u3059\u3002"
      ],
      [
        "\u64cd\u4f5c\u306b\u5408\u308f\u305b\u3066\u30ba\u30fc\u30e0",
        "\u300cAI \u30b9\u30bf\u30b8\u30aa\u300d\u306e\u300c\u30ab\u30e1\u30e9\u30ef\u30fc\u30af\u3092\u751f\u6210\u300d\u3067\u3001\u30af\u30ea\u30c3\u30af\u3084\u30d5\u30a9\u30fc\u30ab\u30b9\u3001\u753b\u9762\u306e\u5909\u5316\u304b\u3089\u30ba\u30fc\u30e0\u306e\u30ad\u30fc\u30d5\u30ec\u30fc\u30e0\u3092\u4f5c\u6210\u3002\u30c9\u30e9\u30c3\u30b0\u3057\u305f\u70b9\u306f\u518d\u751f\u6210\u3057\u3066\u3082\u6b8b\u308a\u307e\u3059\u3002",
        "\u524d\u5f8c\u306e\u5b57\u5e55\u3092\u53c2\u8003\u306b\u3001\u30ba\u30fc\u30e0\u306e\u30bf\u30a4\u30df\u30f3\u30b0\u3084\u9577\u3055\u3092 Cove \u306b\u4efb\u305b\u308b\u3053\u3068\u3082\u3067\u304d\u307e\u3059\u3002\u8aad\u307f\u8fbc\u3093\u3060\u52d5\u753b\u306b\u3082\u624b\u52d5\u3067\u30ad\u30fc\u30d5\u30ec\u30fc\u30e0\u3092\u8ffd\u52a0\u3067\u304d\u307e\u3059\u3002"
      ],
      [
        "\u88fd\u54c1\u540d\u306e\u8868\u8a18\u3068\u8aad\u307f\u65b9\u3092\u767b\u9332",
        "\u300c\u7528\u8a9e\u3068\u767a\u97f3\u300d\u306b\u6b63\u3057\u3044\u8868\u8a18\u3068\u8aa4\u8a8d\u8b58\u3055\u308c\u3084\u3059\u3044\u8868\u8a18\u3092\u767b\u9332\u3057\u307e\u3059\u3002\u65e2\u5b58\u306e\u5b57\u5e55\u3092\u4e00\u62ec\u4fee\u6b63\u3057\u305f\u308a\u3001\u6b21\u306e\u6587\u5b57\u8d77\u3053\u3057\u306b\u9069\u7528\u3057\u305f\u308a\u3067\u304d\u307e\u3059\u3002",
        "\u4f8b\u3048\u3070\u3001\u5b57\u5e55\u306b\u306f\u300cScreenly\u300d\u3068\u8868\u793a\u3057\u3001Cove \u306e\u65b0\u3057\u3044\u30ca\u30ec\u30fc\u30b7\u30e7\u30f3\u3067\u306f\u300cScreen lee\u300d\u3068\u8aad\u307e\u305b\u308b\u3053\u3068\u304c\u3067\u304d\u307e\u3059\u3002\u65e2\u5b58\u306e\u97f3\u58f0\u306f\u518d\u751f\u6210\u3057\u3066\u304f\u3060\u3055\u3044\u3002"
      ],
      [
        "\u7de8\u96c6\u5f8c\u306e\u6642\u9593\u3067\u30c1\u30e3\u30d7\u30bf\u30fc\u3092\u4f5c\u6210",
        "\u30ab\u30c3\u30c8\u3092\u78ba\u8a8d\u3057\u305f\u3089\u3001Cove \u306e\u30ed\u30fc\u30ab\u30eb\u30c1\u30e3\u30c3\u30c8\u30e2\u30c7\u30eb\u3067\u30bf\u30a4\u30c8\u30eb\u3001\u6982\u8981\u3001\u30c1\u30e3\u30d7\u30bf\u30fc\u3092\u751f\u6210\u3057\u307e\u3059\u3002\u6b8b\u3057\u305f\u5b57\u5e55\u3068\u7de8\u96c6\u5f8c\u306e\u6642\u523b\u3060\u3051\u3092\u4f7f\u3044\u307e\u3059\u3002",
        "\u30c1\u30e3\u30d7\u30bf\u30fc\u3092 Markdown \u3067\u30b3\u30d4\u30fc\u3067\u304d\u307e\u3059\u3002SNS \u6295\u7a3f\u306e\u4e0b\u66f8\u304d\u3084\u624b\u9806\u66f8\u306e\u4f5c\u6210\u3001\u30ed\u30fc\u30ab\u30eb\u753b\u50cf\u30e2\u30c7\u30eb\u3067\u306e\u30ab\u30d0\u30fc\u751f\u6210\u3082\u53ef\u80fd\u3067\u3059\u3002\u81ea\u52d5\u6295\u7a3f\u306f\u884c\u3044\u307e\u305b\u3093\u3002"
      ]
    ],
    "demo": "36 \u79d2\u306e\u52d5\u753b\u3067\u30ab\u30c3\u30c8\u3092\u4f53\u9a13",
    "demoLead": "\u884c\u3092\u9078\u3076\u3068\u305d\u306e\u90e8\u5206\u304c\u5fa9\u5143\u3055\u308c\u3001\u3082\u3046\u4e00\u5ea6\u9078\u3076\u3068\u30ab\u30c3\u30c8\u3055\u308c\u307e\u3059\u3002\u30b5\u30f3\u30d7\u30eb\u52d5\u753b\u306e\u9577\u3055\u304c\u3069\u3046\u5909\u308f\u308b\u304b\u8a66\u3057\u3066\u307f\u3066\u304f\u3060\u3055\u3044\u3002",
    "rows": [
      "\u8a00\u3044\u76f4\u3057",
      "\u7e70\u308a\u8fd4\u3057",
      "\u3064\u306a\u304e\u8a00\u8449"
    ],
    "quotes": [
      "\u3082\u3046\u4e00\u5ea6\u3001\u6700\u521d\u304b\u3089\u3002",
      "\u66f2\u7dda\u3067\u30ea\u30ba\u30e0\u304c\u5909\u308f\u308a\u307e\u3059\u3002",
      "\u3048\u3063\u3068\u3001\u3042\u306e\u2026\u2026"
    ],
    "summary": [
      "\u5143\u306e\u9577\u3055",
      "\u7de8\u96c6\u5f8c",
      "\u30ab\u30c3\u30c8"
    ],
    "hint": "\u300cAI \u30ab\u30c3\u30c8\u300d\u3067\u300c\u3053\u306e\u30ab\u30c3\u30c8\u3092\u6bd4\u8f03\u300d\u3092\u9078\u3073\u3001\u5225\u306e\u30d7\u30ec\u30fc\u30e4\u30fc\u3067\u540c\u3058\u7b87\u6240\u3092\u30ab\u30c3\u30c8\u524d\u5f8c\u3067\u805e\u304d\u6bd4\u3079\u3089\u308c\u307e\u3059\u3002\u4ed6\u306e\u7de8\u96c6\u306f\u305d\u306e\u307e\u307e\u6b8b\u308a\u307e\u3059\u3002\u300c\u6587\u5b57\u8d77\u3053\u3057\u300d\u3067\u306f\u5358\u8a9e\u306e\u958b\u59cb\u3068\u7d42\u4e86\u3092\u8abf\u6574\u3067\u304d\u307e\u3059\u3002",
    "exports": "\u7528\u9014\u306b\u5408\u308f\u305b\u3066\u66f8\u304d\u51fa\u3059",
    "formats": [
      "\u97f3\u58f0\u3068\u8868\u793a\u4e2d\u306e\u5b57\u5e55\u3092\u542b\u3080\u52d5\u753b\u3092 H.264 \u307e\u305f\u306f HEVC \u3067\u30ad\u30e5\u30fc\u306b\u8ffd\u52a0\u3067\u304d\u307e\u3059\u3002\u6700\u5927 60 fps\u3001\u9577\u8fba\u306f\u6700\u5927 3,840 \u30d4\u30af\u30bb\u30eb\u3067\u3059\u3002",
      "\u4e0d\u5177\u5408\u306e\u5831\u544a\u3084\u77ed\u3044\u30c7\u30e2\u306b\u4f7f\u3048\u308b\u3001\u97f3\u58f0\u306a\u3057\u306e\u30eb\u30fc\u30d7\u753b\u50cf\u3067\u3059\u300230 \u79d2\u4ee5\u5185\u306b\u30c8\u30ea\u30df\u30f3\u30b0\u3057\u307e\u3059\u3002\u9577\u8fba\u306f\u6700\u5927 720 \u30d4\u30af\u30bb\u30eb\u3001\u6bce\u79d2 10 \u30d5\u30ec\u30fc\u30e0\u3067\u3059\u3002",
      "\u7de8\u96c6\u5f8c\u306e\u52d5\u753b\u306b\u5408\u308f\u305b\u3066\u6642\u523b\u3092\u8abf\u6574\u3057\u305f\u5b57\u5e55\u30d5\u30a1\u30a4\u30eb\u3067\u3059\u3002\u5148\u306b\u5b57\u5e55\u3092\u751f\u6210\u3057\u3066\u5185\u5bb9\u3092\u78ba\u8a8d\u3057\u3066\u304f\u3060\u3055\u3044\u3002",
      "\u624b\u9806\u756a\u53f7\u3001\u6642\u523b\u3001\u8aac\u660e\u6587\u3001\u6ce8\u91c8\u5165\u308a\u306e\u753b\u50cf\u3092\u3072\u3068\u3064\u306e\u6587\u66f8\u306b\u307e\u3068\u3081\u307e\u3059\u3002",
      "README \u306f\u753b\u50cf\u3092\u76f8\u5bfe\u30d1\u30b9\u3067\u53c2\u7167\u3057\u307e\u3059\u3002\u753b\u50cf\u3068\u4e00\u7dd2\u306b\u30d5\u30a9\u30eb\u30c0\u3054\u3068\u79fb\u52d5\u3057\u3066\u304f\u3060\u3055\u3044\u3002",
      "\u30d6\u30e9\u30a6\u30b6\u3067\u76f4\u63a5\u958b\u304f\u3068\u30aa\u30d5\u30e9\u30a4\u30f3\u3067\u30db\u30c3\u30c8\u30b9\u30dd\u30c3\u30c8\u3084\u5206\u5c90\u3001\u81ea\u52d5\u518d\u751f\u3092\u4f7f\u3048\u307e\u3059\u3002\u753b\u50cf\u30d3\u30e5\u30fc\u30a2\u3067\u306f\u6700\u521d\u306e\u624b\u9806\u3060\u3051\u304c\u8868\u793a\u3055\u308c\u308b\u5834\u5408\u304c\u3042\u308a\u307e\u3059\u3002"
    ],
    "cove": "Screenly \u3068 Cove \u306e\u95a2\u4fc2",
    "overview": "Screenly \u306f\u5358\u72ec\u3067\u4f7f\u3048\u308b\u30aa\u30fc\u30d7\u30f3\u30bd\u30fc\u30b9\u306e Mac \u30a2\u30d7\u30ea\u3067\u3059\u3002\u30a2\u30ab\u30a6\u30f3\u30c8\u3084 Cove \u304c\u306a\u304f\u3066\u3082\u53ce\u9332\u3001\u7de8\u96c6\u30013 \u5f62\u5f0f\u3078\u306e\u66f8\u304d\u51fa\u3057\u304c\u3067\u304d\u307e\u3059\u3002",
    "relation": "Cove \u306f\u540c\u3058\u30c1\u30fc\u30e0\u304c\u958b\u767a\u3057\u305f\u30ed\u30fc\u30ab\u30eb AI \u30e2\u30c7\u30eb\u3092\u7ba1\u7406\u3059\u308b Mac \u30a2\u30d7\u30ea\u3067\u3059\u3002hicove.io \u304b\u3089\u5165\u624b\u3067\u304d\u307e\u3059\u3002Screenly \u306f Cove SDK \u3092\u901a\u3058\u3066\u7121\u97f3\u306e\u9332\u753b\u304b\u3089\u624b\u9806\u3001\u5b57\u5e55\u3001\u30ab\u30e1\u30e9\u306e\u52d5\u304d\u3001\u30ca\u30ec\u30fc\u30b7\u30e7\u30f3\u3092\u4f5c\u6210\u3067\u304d\u307e\u3059\u3002\u97f3\u58f0\u5408\u6210\u3001\u753b\u50cf\u8a8d\u8b58\u3001\u5358\u8a9e\u3054\u3068\u306e\u30bf\u30a4\u30df\u30f3\u30b0\u306b\u306f\u5bfe\u5fdc\u30e2\u30c7\u30eb\u3068 Cove \u306e\u30c7\u30b9\u30af\u30c8\u30c3\u30d7\u30a2\u30d7\u30ea\u6a29\u9650\u304c\u5fc5\u8981\u3067\u3059\u3002",
    "pair": [
      [
        "\u30e2\u30c7\u30eb\u3092\u7528\u610f",
        "\u540c\u3058 Mac \u3067 Cove \u3092\u958b\u304d\u3001\u300c\u3053\u306e Mac \u4e0a\u300d\u3067\u5b57\u5e55\u7528\u306e\u6587\u5b57\u8d77\u3053\u3057\u30e2\u30c7\u30eb\u3068\u3001\u30ab\u30c3\u30c8\u3084\u30ce\u30fc\u30c8\u7528\u306e\u30c1\u30e3\u30c3\u30c8\u30e2\u30c7\u30eb\u3092\u30a4\u30f3\u30b9\u30c8\u30fc\u30eb\u3057\u307e\u3059\u3002"
      ],
      [
        "\u30b3\u30fc\u30c9\u3092\u767a\u884c",
        "Cove \u306e\u300c\u8a2d\u5b9a \u2192 \u4e00\u822c \u2192 \u30c7\u30b9\u30af\u30c8\u30c3\u30d7\u30a2\u30d7\u30ea\u300d\u3067\u63a5\u7d9a\u540d\u3092 Screenly \u306b\u8a2d\u5b9a\u3057\u3001\u97f3\u58f0\u306e\u6587\u5b57\u8d77\u3053\u3057\u3068\u5fc5\u8981\u306a\u6a5f\u80fd\u3092\u6709\u52b9\u306b\u3057\u3066\u30b3\u30fc\u30c9\u3092\u767a\u884c\u3057\u307e\u3059\u3002"
      ],
      [
        "Screenly \u306b\u63a5\u7d9a",
        "\u300cCove \u306b\u63a5\u7d9a\u300d\u3067 5 \u5206\u4ee5\u5185\u306b\u30b3\u30fc\u30c9\u3092\u5165\u529b\u3057\u3001\u5229\u7528\u4e2d\u306f Cove \u3092\u8d77\u52d5\u3057\u305f\u307e\u307e\u306b\u3057\u307e\u3059\u3002\u5bfe\u5fdc\u7248\u3067\u306f\u82f1\u8a9e\u3001\u4e2d\u56fd\u8a9e\u3001\u65e5\u672c\u8a9e\u306e\u97f3\u58f0\u3092\u5408\u6210\u3067\u304d\u307e\u3059\u3002\u5358\u8a9e\u306e\u6642\u9593\u60c5\u5831\u306b\u306f macOS 26 \u3068\u30a4\u30f3\u30b9\u30c8\u30fc\u30eb\u6e08\u307f\u306e\u97f3\u58f0\u8a00\u8a9e\u304c\u5fc5\u8981\u3067\u3059\u3002"
      ]
    ],
    "coveLinks": [
      "hicove.io \u3067 Cove \u3092\u5165\u624b \u2197",
      "Cove SDK \u3092\u898b\u308b \u2197"
    ],
    "dataTitle": "\u30d5\u30a1\u30a4\u30eb\u306e\u4fdd\u5b58\u5834\u6240",
    "dataText": "\u53ce\u9332\u3057\u305f\u52d5\u753b\u306f ~/Movies/Screenly \u306b\u3001\u6697\u53f7\u5316\u3055\u308c\u3066\u3044\u306a\u3044\u30d7\u30ed\u30b8\u30a7\u30af\u30c8\u3001\u5c65\u6b74\u3001\u30ca\u30ec\u30fc\u30b7\u30e7\u30f3\u306f ~/Library/Application Support/Screenly \u306b\u4fdd\u5b58\u3055\u308c\u307e\u3059\u3002\u6587\u5b57\u8d77\u3053\u3057\u3084\u6ce2\u5f62\u306e\u30ad\u30e3\u30c3\u30b7\u30e5\u306f ~/Library/Caches/Screenly \u306b\u6b8b\u308a\u307e\u3059\u3002\u30a2\u30d7\u30ea\u3092\u524a\u9664\u3057\u3066\u3082\u3053\u308c\u3089\u306e\u30d5\u30a1\u30a4\u30eb\u306f\u6b8b\u308a\u307e\u3059\u3002",
    "downloadEnd": "Mac \u7248 Screenly \u3092\u5165\u624b",
    "guideScreens": [
      [
        "\u64cd\u4f5c\u30c7\u30e2",
        "\u6b21\u306e\u624b\u9806\u3068\u6700\u5f8c\u306e\u624b\u9806\u306b\u79fb\u52d5\u3059\u308b\u30db\u30c3\u30c8\u30b9\u30dd\u30c3\u30c8\u3002"
      ],
      [
        "\u753b\u50cf\u30ac\u30a4\u30c9",
        "\u753b\u50cf\u3068\u8aac\u660e\u3092\u624b\u9806\u3054\u3068\u306b\u8abf\u6574\u3067\u304d\u308b\u7de8\u96c6\u753b\u9762\u3002"
      ],
      [
        "\u53ce\u9332\u5f8c",
        "\u53ce\u9332\u5f8c\u306b\u52d5\u753b\u3001\u753b\u50cf\u4ed8\u304d\u30ac\u30a4\u30c9\u3001\u64cd\u4f5c\u30c7\u30e2\u304b\u3089\u5f62\u5f0f\u3092\u9078\u629e\u3002"
      ]
    ]
  }
};

function showTour(locale) {
  const t = tourCopy[locale];
  const modes = ["capture", "style", "captions", "notes"];
  const find = selector => document.querySelector(selector);
  const put = (selector, value) => { find(selector).textContent = value; };
  const all = selector => [...document.querySelectorAll(selector)];
  const bind = (link, activate) => {
    link.setAttribute("role", "button");
    link.addEventListener("click", event => {
      event.preventDefault();
      activate();
    });
    link.addEventListener("keydown", event => {
      if (event.key === " ") {
        event.preventDefault();
        activate();
      }
    });
  };

  put(".site-nav .cove-link", t.nav);
  put(".connection strong", t.lead);
  put(".connection a", t.more);
  const guideTabs = all(".guide-tabs a");
  const guideImage = find(".guide-art img");
  const guideLink = find(".guide-art a");
  const suffix = locale === "en" ? "" : "-" + locale;
  function showGuide(index) {
    guideTabs.forEach((tab, i) => tab.setAttribute("aria-pressed", String(i === index)));
    guideImage.alt = t.guideScreens[index][1];
    guideImage.src = guideLink.href = guideTabs[index].href;
  }
  guideTabs.forEach((tab, i) => {
    tab.textContent = t.guideScreens[i][0];
    tab.href = tab.href.replace(".png", suffix + ".png");
    bind(tab, () => showGuide(i));
  });
  showGuide(0);

  put("#tour", t.tour);
  const controls = all(".tour-tabs a");
  const image = find(".tour-image img");
  function selectPanel(index) {
    controls.forEach((control, i) => control.setAttribute("aria-pressed", String(i === index)));
    const [title, first, next] = t.panels[index];
    image.alt = "Screenly / " + t.tabs[index];
    image.src = "assets/tour/" + modes[index] + "-" + locale + ".jpg";
    put(".panel-title", title);
    put(".panel-first", first);
    put(".panel-next", next);
  }
  controls.forEach((control, i) => {
    control.textContent = t.tabs[i];
    bind(control, () => selectPanel(i));
  });
  selectPanel(0);

  put("#try", t.demo);
  put(".demo-lead", t.demoLead);
  put(".demo-hint", t.hint);
  const lines = all(".demo-lines a");
  // Durations of the three highlighted ranges in the example, in tenths of a second.
  const durations = [21, 27, 15];
  function updateDuration() {
    const removed = lines.reduce((sum, line, i) =>
      sum + (line.getAttribute("aria-pressed") === "true" ? durations[i] : 0), 0);
    lines.forEach((line, i) => {
      const color = line.getAttribute("aria-pressed") === "true" ? "#ff8497" : "#a897ff";
      find(".demo-lines").style.setProperty("--cut-" + i, color);
    });
    const times = [360, 360 - removed, removed];
    all(".demo-times li").forEach((item, index) => {
      item.querySelector("strong").textContent = t.summary[index];
      item.lastChild.nodeValue = " " + (times[index] / 10).toFixed(1) + " s";
    });
  }
  lines.forEach((line, i) => {
    line.querySelector("em").textContent = t.rows[i];
    line.querySelector(".quote").textContent = t.quotes[i];
    line.setAttribute("aria-pressed", "true");
    bind(line, () => {
      line.setAttribute("aria-pressed", String(line.getAttribute("aria-pressed") !== "true"));
      updateDuration();
    });
  });
  updateDuration();

  put("#formats", t.exports);
  all(".formats li").forEach((item, i) => { item.lastChild.nodeValue = " " + t.formats[i]; });
  put("#cove", t.cove);
  put(".independent", t.overview);
  put(".relation", t.relation);
  all(".cove-links a").forEach((link, i) => { link.textContent = t.coveLinks[i]; });
  all(".pair li").forEach((item, i) => {
    item.querySelector("strong").textContent = t.pair[i][0];
    item.lastChild.nodeValue = " " + t.pair[i][1];
  });
  put(".storage-title", t.dataTitle);
  put(".storage", t.dataText);
  put(".get-screenly a", t.downloadEnd);
}

showTour(document.documentElement.lang);
