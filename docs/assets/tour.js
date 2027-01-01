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
        "Choose exactly what viewers see",
        "Select a display, a window or an area at least 64 \u00d7 64 points. Check the preview before you start. For an existing clip, drag the movie onto Screenly.",
        "Turn on system audio, microphone narration or both. Use the menu bar timer to stop. The original H.264 movie stays in ~/Movies/Screenly."
      ],
      [
        "Direct attention to each click",
        "Enable cursor effects before recording. In Style, set the zoom level, cursor halo and click rings. Choose a background and adjust the inset. Imported movies have no click data.",
        "Drag either end of the timeline to trim. Remove pauses finds quiet sections of 1.1 seconds or longer. Preview the result in case a silent action matters."
      ],
      [
        "Check the words against the recording",
        "Connect Cove, then choose a transcription model and the language you spoke. Screenly sends short audio clips to the model. Pauses and segments up to six seconds long determine approximate timing.",
        "Select a timestamp to hear a line, correct the text and choose whether to show it on the video. Finish corrections before AI Cut. Regenerating captions clears speech cuts."
      ],
      [
        "Publish chapters that match the edit",
        "After reviewing cuts, ask a local Cove chat model for a title, a short description and chapter headings. Screenly uses the retained captions and their edited times.",
        "Copy the result as Markdown for your video description. Generate it again if you change the cut so the chapter times stay in sync."
      ]
    ],
    "demo": "Try a 36-second edit",
    "demoLead": "This example mirrors the highlighted cuts above. Select a line to restore it, then select it again to cut it. The preview duration changes with each choice.",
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
    "hint": "In the app, Auto cut classifies whole caption lines. Screenly applies the matching audio and video cuts to the preview. A mistake inside a retained line cannot be removed separately. Disable AI cuts to compare with the original.",
    "exports": "What you can export",
    "formats": [
      "A video with recorded sound and any visible captions burned in. Up to 30 fps and 3,840 pixels on the long edge.",
      "A silent loop for an issue or a short demo. Trim to 30 seconds or less. Up to 720 pixels on the long edge at 10 fps.",
      "A separate subtitle file with timings adjusted to the edited video. Generate and review captions first."
    ],
    "cove": "How Screenly works with Cove",
    "overview": "Screenly is a standalone, open-source Mac app. You can record, import, trim, remove pauses, style and export without installing Cove or creating an account.",
    "relation": "Cove is a separate AI workspace for Mac from the same team. Get it at hicove.io. Screenly connects to the running Cove app through the Cove SDK for transcription, AI Cut and AI Notes. Models are installed in Cove and are not included in the Screenly download.",
    "pair": [
      [
        "Install models",
        "Open Cove on this Mac. Under On this Mac, install a transcription model for captions and a chat model for edits and notes."
      ],
      [
        "Create a code",
        "Open Settings \u2192 General \u2192 Desktop apps in Cove. Name the connection Screenly, enable Audio transcription and create a one-time code."
      ],
      [
        "Connect Screenly",
        "Choose Connect Cove in Screenly, enter the code within five minutes and select the two models. Keep Cove running. Revoke the connection in Cove at any time."
      ]
    ],
    "coveLinks": [
      "Get Cove at hicove.io \u2197",
      "Explore the Cove SDK \u2197"
    ],
    "dataTitle": "Where your files go",
    "dataText": "Originals stay in ~/Movies/Screenly. Screenly saves project metadata, captions, click coordinates and notes as unencrypted JSON under ~/Library/Application Support/Screenly/Projects. Deleting the app leaves these files on your Mac.",
    "downloadEnd": "Download Screenly for Mac"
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
        "\u51b3\u5b9a\u89c2\u4f17\u80fd\u770b\u5230\u4ec0\u4e48",
        "\u9009\u62e9\u6574\u4e2a\u663e\u793a\u5668\u3001\u5355\u4e2a\u7a97\u53e3\uff0c\u6216\u81f3\u5c11 64 \u00d7 64 \u70b9\u7684\u81ea\u9009\u533a\u57df\u3002\u5f00\u59cb\u524d\u5148\u6838\u5bf9\u9884\u89c8\u56fe\u3002\u5df2\u6709\u89c6\u9891\u4e5f\u53ef\u4ee5\u76f4\u63a5\u62d6\u5165 Screenly\u3002",
        "\u7cfb\u7edf\u58f0\u97f3\u548c\u9ea6\u514b\u98ce\u53ef\u5206\u522b\u5f00\u542f\uff0c\u4e5f\u80fd\u4e00\u8d77\u5f55\u3002\u70b9\u51fb\u83dc\u5355\u680f\u7684\u8ba1\u65f6\u5668\u505c\u6b62\u5f55\u5236\uff0cH.264 \u539f\u7247\u4f1a\u4fdd\u5b58\u5728 ~/Movies/Screenly\u3002"
      ],
      [
        "\u8ba9\u89c2\u4f17\u770b\u6e05\u6bcf\u6b21\u70b9\u51fb",
        "\u5f55\u5236\u524d\u5f00\u542f\u5149\u6807\u6548\u679c\u3002\u8fdb\u5165\u300c\u6837\u5f0f\u300d\u8c03\u6574\u7f29\u653e\u3001\u5149\u6807\u9ad8\u4eae\u548c\u70b9\u51fb\u6ce2\u7eb9\uff0c\u8fd8\u53ef\u66f4\u6362\u80cc\u666f\u3001\u8c03\u6574\u753b\u9762\u8fb9\u8ddd\u3002\u5bfc\u5165\u7684\u89c6\u9891\u6ca1\u6709\u70b9\u51fb\u8f68\u8ff9\u3002",
        "\u62d6\u52a8\u65f6\u95f4\u7ebf\u4e24\u7aef\u88c1\u6389\u7247\u5934\u7247\u5c3e\u3002\u79fb\u9664\u505c\u987f\u4f1a\u67e5\u627e\u6301\u7eed\u81f3\u5c11 1.1 \u79d2\u7684\u5b89\u9759\u7247\u6bb5\u3002\u5bfc\u51fa\u524d\u5148\u56de\u653e\uff0c\u907f\u514d\u526a\u6389\u65e0\u58f0\u7684\u64cd\u4f5c\u6b65\u9aa4\u3002"
      ],
      [
        "\u8fb9\u542c\u539f\u58f0\uff0c\u8fb9\u6821\u5bf9\u5b57\u5e55",
        "\u8fde\u63a5 Cove\uff0c\u9009\u62e9\u8f6c\u5199\u6a21\u578b\u548c\u5f55\u97f3\u4f7f\u7528\u7684\u8bed\u8a00\u3002Screenly \u5c06\u97f3\u9891\u5206\u6210\u77ed\u7247\u6bb5\u9001\u5230\u672c\u673a\u6a21\u578b\uff0c\u6839\u636e\u505c\u987f\u6216\u6700\u957f\u516d\u79d2\u7684\u5206\u6bb5\u4f30\u7b97\u5b57\u5e55\u65f6\u95f4\u3002",
        "\u70b9\u51fb\u65f6\u95f4\u6233\u56de\u542c\uff0c\u76f4\u63a5\u6539\u6b63\u9519\u5b57\uff0c\u518d\u51b3\u5b9a\u662f\u5426\u628a\u5b57\u5e55\u663e\u793a\u5728\u89c6\u9891\u4e2d\u3002\u5148\u6821\u5bf9\uff0c\u518d\u505a AI \u526a\u8f91\u3002\u91cd\u65b0\u751f\u6210\u5b57\u5e55\u4f1a\u6e05\u7a7a\u4e4b\u524d\u7684 AI \u526a\u8f91\u3002"
      ],
      [
        "\u8ba9\u7ae0\u8282\u65f6\u95f4\u5bf9\u5e94\u6700\u7ec8\u6210\u7247",
        "\u786e\u8ba4\u526a\u8f91\u540e\uff0c\u4f7f\u7528 Cove \u7684\u672c\u5730\u5bf9\u8bdd\u6a21\u578b\u751f\u6210\u6807\u9898\u3001\u7b80\u4ecb\u548c\u7ae0\u8282\u3002Screenly \u53ea\u91c7\u7528\u4fdd\u7559\u4e0b\u6765\u7684\u5b57\u5e55\uff0c\u5e76\u6309\u526a\u8f91\u540e\u7684\u65f6\u95f4\u6807\u8bb0\u7ae0\u8282\u3002",
        "\u5c06\u7ed3\u679c\u590d\u5236\u4e3a Markdown\uff0c\u7c98\u8d34\u5230\u89c6\u9891\u7b80\u4ecb\u3002\u540e\u7eed\u5982\u679c\u8c03\u6574\u526a\u8f91\uff0c\u91cd\u65b0\u751f\u6210\u7b14\u8bb0\u5373\u53ef\u66f4\u65b0\u65f6\u95f4\u3002"
      ]
    ],
    "demo": "\u8bd5\u526a\u4e00\u6bb5 36 \u79d2\u7684\u5f55\u5c4f",
    "demoLead": "\u4e0b\u9762\u662f\u4e0a\u56fe\u6807\u51fa\u7684\u4e09\u5904\u526a\u8f91\u3002\u70b9\u4e00\u884c\u6062\u590d\u539f\u58f0\u548c\u753b\u9762\uff0c\u518d\u70b9\u4e00\u6b21\u91cd\u65b0\u526a\u6389\u3002\u770b\u770b\u6210\u7247\u65f6\u957f\u4f1a\u600e\u6837\u53d8\u5316\u3002",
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
    "hint": "\u5e94\u7528\u91cc\u7684\u300c\u81ea\u52a8\u526a\u8f91\u300d\u6309\u6574\u6761\u5b57\u5e55\u5224\u65ad\u662f\u5426\u5220\u51cf\u3002\u9884\u89c8\u4e2d\u7684\u58f0\u97f3\u548c\u753b\u9762\u4f1a\u4e00\u8d77\u526a\u6389\uff0c\u4fdd\u7559\u53e5\u5b50\u4e2d\u7684\u5355\u4e2a\u9519\u5b57\u65e0\u6cd5\u5355\u72ec\u5207\u9664\u3002\u5173\u95ed\u300c\u5e94\u7528 AI \u526a\u8f91\u300d\u5373\u53ef\u5bf9\u6bd4\u539f\u7247\u3002",
    "exports": "\u6309\u7528\u9014\u9009\u62e9\u5bfc\u51fa\u683c\u5f0f",
    "formats": [
      "\u4fdd\u7559\u5f55\u5236\u7684\u58f0\u97f3\uff0c\u5e76\u5c06\u53ef\u89c1\u5b57\u5e55\u70e7\u5f55\u5230\u753b\u9762\u4e2d\u3002\u6700\u9ad8 30 \u5e27/\u79d2\uff0c\u957f\u8fb9\u6700\u591a 3840 \u50cf\u7d20\u3002",
      "\u9002\u5408\u95ee\u9898\u53cd\u9988\u6216\u7b80\u77ed\u6f14\u793a\u7684\u65e0\u58f0\u5faa\u73af\u52a8\u56fe\u3002\u5148\u88c1\u81f3 30 \u79d2\u4ee5\u5185\uff0c\u957f\u8fb9\u6700\u591a 720 \u50cf\u7d20\uff0c\u6bcf\u79d2 10 \u5e27\u3002",
      "\u5355\u72ec\u4fdd\u5b58\u5b57\u5e55\u6587\u4ef6\uff0c\u65f6\u95f4\u6233\u4f1a\u8ddf\u968f\u6210\u7247\u91cd\u65b0\u8ba1\u7b97\u3002\u5bfc\u51fa\u524d\u9700\u5148\u751f\u6210\u5e76\u6821\u5bf9\u5b57\u5e55\u3002"
    ],
    "cove": "Screenly \u548c Cove \u662f\u4ec0\u4e48\u5173\u7cfb\uff1f",
    "overview": "Screenly \u662f\u4e00\u6b3e\u72ec\u7acb\u7684\u5f00\u6e90 Mac \u5e94\u7528\u3002\u65e0\u9700\u5b89\u88c5 Cove \u6216\u6ce8\u518c\u8d26\u53f7\uff0c\u5c31\u80fd\u5f55\u5c4f\u3001\u5bfc\u5165\u89c6\u9891\u3001\u88c1\u526a\u3001\u79fb\u9664\u505c\u987f\u3001\u8c03\u6574\u6837\u5f0f\u548c\u5bfc\u51fa\u3002",
    "relation": "Cove \u662f\u540c\u4e00\u56e2\u961f\u5f00\u53d1\u7684\u53e6\u4e00\u6b3e Mac AI \u5de5\u4f5c\u7a7a\u95f4\uff0c\u53ef\u4ece hicove.io \u4e0b\u8f7d\u3002Screenly \u901a\u8fc7 Cove SDK \u8fde\u63a5\u6b63\u5728\u672c\u673a\u8fd0\u884c\u7684 Cove\uff0c\u4f7f\u7528\u5b83\u7684\u6a21\u578b\u751f\u6210\u5b57\u5e55\u3001\u8fdb\u884c AI \u526a\u8f91\u548c\u64b0\u5199\u7b14\u8bb0\u3002\u6a21\u578b\u9700\u5728 Cove \u4e2d\u5355\u72ec\u5b89\u88c5\uff0cScreenly \u5b89\u88c5\u5305\u4e0d\u5305\u542b\u6a21\u578b\u3002",
    "pair": [
      [
        "\u5b89\u88c5\u672c\u5730\u6a21\u578b",
        "\u5728\u540c\u4e00\u53f0 Mac \u4e0a\u6253\u5f00 Cove\uff0c\u8fdb\u5165\u300c\u5728\u8fd9\u53f0 Mac \u4e0a\u300d\uff0c\u5b89\u88c5\u7528\u4e8e\u5b57\u5e55\u7684\u8bed\u97f3\u8f6c\u5199\u6a21\u578b\u548c\u7528\u4e8e\u526a\u8f91\u3001\u7b14\u8bb0\u7684\u5bf9\u8bdd\u6a21\u578b\u3002"
      ],
      [
        "\u751f\u6210\u914d\u5bf9\u7801",
        "\u5728 Cove \u7684\u300c\u8bbe\u7f6e \u2192 \u901a\u7528 \u2192 \u684c\u9762\u5e94\u7528\u300d\u4e2d\u65b0\u5efa\u540d\u4e3a Screenly \u7684\u8fde\u63a5\uff0c\u542f\u7528\u97f3\u9891\u8f6c\u5199\uff0c\u751f\u6210\u4e00\u6b21\u6027\u914d\u5bf9\u7801\u3002"
      ],
      [
        "\u8fde\u63a5 Screenly",
        "\u5728 Screenly \u4e2d\u70b9\u51fb\u300c\u8fde\u63a5 Cove\u300d\uff0c\u4e94\u5206\u949f\u5185\u8f93\u5165\u914d\u5bf9\u7801\u5e76\u9009\u62e9\u4e24\u4e2a\u6a21\u578b\u3002\u4f7f\u7528\u65f6\u4fdd\u6301 Cove \u8fd0\u884c\uff0c\u53ef\u968f\u65f6\u5728 Cove \u4e2d\u64a4\u9500\u8fde\u63a5\u3002"
      ]
    ],
    "coveLinks": [
      "\u524d\u5f80 hicove.io \u4e0b\u8f7d Cove \u2197",
      "\u67e5\u770b Cove SDK \u2197"
    ],
    "dataTitle": "\u5f55\u5236\u6587\u4ef6\u4fdd\u5b58\u5728\u54ea\u91cc\uff1f",
    "dataText": "\u539f\u7247\u4fdd\u5b58\u5728 ~/Movies/Screenly\u3002\u9879\u76ee\u8def\u5f84\u3001\u5b57\u5e55\u3001\u70b9\u51fb\u5750\u6807\u548c\u7b14\u8bb0\u4ee5\u672a\u52a0\u5bc6\u7684 JSON \u6587\u4ef6\u4fdd\u5b58\u5728 ~/Library/Application Support/Screenly/Projects\u3002\u5378\u8f7d\u5e94\u7528\u540e\uff0c\u8fd9\u4e9b\u6587\u4ef6\u4ecd\u4fdd\u7559\u5728\u672c\u673a\u3002",
    "downloadEnd": "\u4e0b\u8f7d Mac \u7248 Screenly"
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
        "\u898b\u305b\u305f\u3044\u7bc4\u56f2\u3060\u3051\u3092\u53ce\u9332",
        "\u753b\u9762\u5168\u4f53\u3001\u30a6\u30a4\u30f3\u30c9\u30a6\u3001\u307e\u305f\u306f 64 \u00d7 64 \u30dd\u30a4\u30f3\u30c8\u4ee5\u4e0a\u306e\u7bc4\u56f2\u3092\u9078\u3073\u3001\u30d7\u30ec\u30d3\u30e5\u30fc\u3067\u78ba\u8a8d\u3057\u307e\u3059\u3002\u624b\u5143\u306e\u52d5\u753b\u306f\u30c9\u30e9\u30c3\u30b0\u3057\u3066\u8aad\u307f\u8fbc\u3081\u307e\u3059\u3002",
        "\u30b7\u30b9\u30c6\u30e0\u97f3\u58f0\u3068\u30de\u30a4\u30af\u306f\u500b\u5225\u306b\u3082\u540c\u6642\u306b\u3082\u4f7f\u3048\u307e\u3059\u3002\u30e1\u30cb\u30e5\u30fc\u30d0\u30fc\u306e\u30bf\u30a4\u30de\u30fc\u3092\u30af\u30ea\u30c3\u30af\u3057\u3066\u505c\u6b62\u3059\u308b\u3068\u3001\u5143\u306e H.264 \u52d5\u753b\u304c ~/Movies/Screenly \u306b\u4fdd\u5b58\u3055\u308c\u307e\u3059\u3002"
      ],
      [
        "\u30af\u30ea\u30c3\u30af\u3057\u305f\u4f4d\u7f6e\u3092\u898b\u3084\u3059\u304f",
        "\u53ce\u9332\u524d\u306b\u30ab\u30fc\u30bd\u30eb\u52b9\u679c\u3092\u30aa\u30f3\u306b\u3057\u307e\u3059\u3002\u30b9\u30bf\u30a4\u30eb\u3067\u30ba\u30fc\u30e0\u3001\u30ab\u30fc\u30bd\u30eb\u306e\u5f37\u8abf\u3001\u30af\u30ea\u30c3\u30af\u306e\u6ce2\u7d0b\u3084\u80cc\u666f\u3001\u4f59\u767d\u3092\u8abf\u6574\u3067\u304d\u307e\u3059\u3002\u8aad\u307f\u8fbc\u3093\u3060\u52d5\u753b\u306b\u306f\u30af\u30ea\u30c3\u30af\u60c5\u5831\u304c\u3042\u308a\u307e\u305b\u3093\u3002",
        "\u30bf\u30a4\u30e0\u30e9\u30a4\u30f3\u306e\u4e21\u7aef\u3092\u30c9\u30e9\u30c3\u30b0\u3057\u3066\u30c8\u30ea\u30df\u30f3\u30b0\u3057\u307e\u3059\u3002\u7121\u97f3\u30ab\u30c3\u30c8\u306f 1.1 \u79d2\u4ee5\u4e0a\u306e\u9759\u304b\u306a\u533a\u9593\u3092\u691c\u51fa\u3057\u307e\u3059\u3002\u97f3\u306e\u306a\u3044\u64cd\u4f5c\u304c\u6d88\u3048\u3066\u3044\u306a\u3044\u304b\u3001\u518d\u751f\u3057\u3066\u78ba\u8a8d\u3057\u307e\u3057\u3087\u3046\u3002"
      ],
      [
        "\u805e\u304d\u306a\u304c\u3089\u5b57\u5e55\u3092\u4fee\u6b63",
        "Cove \u306b\u63a5\u7d9a\u3057\u3001\u6587\u5b57\u8d77\u3053\u3057\u30e2\u30c7\u30eb\u3068\u8a71\u3057\u305f\u8a00\u8a9e\u3092\u9078\u629e\u3057\u307e\u3059\u3002\u77ed\u3044\u97f3\u58f0\u3092\u30ed\u30fc\u30ab\u30eb\u30e2\u30c7\u30eb\u306b\u6e21\u3057\u3001\u9593\u306e\u9577\u3055\u3084\u6700\u9577 6 \u79d2\u306e\u533a\u5207\u308a\u3092\u3082\u3068\u306b\u5b57\u5e55\u306e\u6642\u9593\u3092\u63a8\u5b9a\u3057\u307e\u3059\u3002",
        "\u6642\u523b\u3092\u30af\u30ea\u30c3\u30af\u3057\u3066\u805e\u304d\u76f4\u3057\u3001\u6587\u5b57\u3092\u4fee\u6b63\u3057\u3066\u6620\u50cf\u306b\u8868\u793a\u3059\u308b\u304b\u9078\u3073\u307e\u3059\u3002\u5b57\u5e55\u3092\u518d\u751f\u6210\u3059\u308b\u3068 AI \u30ab\u30c3\u30c8\u304c\u30ea\u30bb\u30c3\u30c8\u3055\u308c\u308b\u306e\u3067\u3001\u5148\u306b\u6821\u6b63\u3057\u307e\u3057\u3087\u3046\u3002"
      ],
      [
        "\u7de8\u96c6\u5f8c\u306e\u6642\u9593\u3067\u30c1\u30e3\u30d7\u30bf\u30fc\u3092\u4f5c\u6210",
        "\u30ab\u30c3\u30c8\u3092\u78ba\u8a8d\u3057\u305f\u3089\u3001Cove \u306e\u30ed\u30fc\u30ab\u30eb\u30c1\u30e3\u30c3\u30c8\u30e2\u30c7\u30eb\u3067\u30bf\u30a4\u30c8\u30eb\u3001\u6982\u8981\u3001\u30c1\u30e3\u30d7\u30bf\u30fc\u3092\u751f\u6210\u3057\u307e\u3059\u3002\u6b8b\u3057\u305f\u5b57\u5e55\u3068\u7de8\u96c6\u5f8c\u306e\u6642\u523b\u3060\u3051\u3092\u4f7f\u3044\u307e\u3059\u3002",
        "Markdown \u3068\u3057\u3066\u30b3\u30d4\u30fc\u3057\u3001\u52d5\u753b\u306e\u8aac\u660e\u6b04\u306b\u8cbc\u308a\u4ed8\u3051\u3089\u308c\u307e\u3059\u3002\u30ab\u30c3\u30c8\u3092\u5909\u66f4\u3057\u305f\u3089\u3001\u3082\u3046\u4e00\u5ea6\u751f\u6210\u3057\u3066\u6642\u523b\u3092\u66f4\u65b0\u3057\u3066\u304f\u3060\u3055\u3044\u3002"
      ]
    ],
    "demo": "36 \u79d2\u306e\u52d5\u753b\u3067\u30ab\u30c3\u30c8\u3092\u4f53\u9a13",
    "demoLead": "\u4e0a\u306e\u753b\u9762\u3067\u9078\u629e\u3055\u308c\u305f 3 \u304b\u6240\u3092\u8a66\u305b\u307e\u3059\u3002\u884c\u3092\u9078\u3076\u3068\u97f3\u58f0\u3068\u6620\u50cf\u304c\u623b\u308a\u3001\u3082\u3046\u4e00\u5ea6\u9078\u3076\u3068\u30ab\u30c3\u30c8\u3055\u308c\u307e\u3059\u3002\u7de8\u96c6\u5f8c\u306e\u9577\u3055\u3092\u78ba\u8a8d\u3057\u3066\u307f\u307e\u3057\u3087\u3046\u3002",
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
    "hint": "\u30a2\u30d7\u30ea\u306e\u81ea\u52d5\u30ab\u30c3\u30c8\u306f\u5b57\u5e55\u306e\u884c\u5358\u4f4d\u3067\u5224\u5b9a\u3057\u3001\u97f3\u58f0\u3068\u6620\u50cf\u3092\u4e00\u7dd2\u306b\u30ab\u30c3\u30c8\u3057\u307e\u3059\u3002\u6b8b\u3057\u305f\u884c\u306e\u9014\u4e2d\u306b\u3042\u308b\u4e00\u8a9e\u3060\u3051\u3092\u5207\u308a\u53d6\u308b\u3053\u3068\u306f\u3067\u304d\u307e\u305b\u3093\u3002AI \u30ab\u30c3\u30c8\u3092\u30aa\u30d5\u306b\u3059\u308b\u3068\u5143\u306e\u6620\u50cf\u3068\u6bd4\u8f03\u3067\u304d\u307e\u3059\u3002",
    "exports": "\u7528\u9014\u306b\u5408\u308f\u305b\u3066\u66f8\u304d\u51fa\u3059",
    "formats": [
      "\u53ce\u9332\u3057\u305f\u97f3\u58f0\u3068\u3001\u8868\u793a\u4e2d\u306e\u5b57\u5e55\u3092\u713c\u304d\u8fbc\u3093\u3060\u52d5\u753b\u3067\u3059\u3002\u6700\u5927 30 fps\u3001\u9577\u8fba\u306f\u6700\u5927 3,840 \u30d4\u30af\u30bb\u30eb\u3067\u3059\u3002",
      "\u4e0d\u5177\u5408\u306e\u5831\u544a\u3084\u77ed\u3044\u30c7\u30e2\u306b\u4f7f\u3048\u308b\u3001\u97f3\u58f0\u306a\u3057\u306e\u30eb\u30fc\u30d7\u753b\u50cf\u3067\u3059\u300230 \u79d2\u4ee5\u5185\u306b\u30c8\u30ea\u30df\u30f3\u30b0\u3057\u307e\u3059\u3002\u9577\u8fba\u306f\u6700\u5927 720 \u30d4\u30af\u30bb\u30eb\u3001\u6bce\u79d2 10 \u30d5\u30ec\u30fc\u30e0\u3067\u3059\u3002",
      "\u7de8\u96c6\u5f8c\u306e\u52d5\u753b\u306b\u5408\u308f\u305b\u3066\u6642\u523b\u3092\u8abf\u6574\u3057\u305f\u5b57\u5e55\u30d5\u30a1\u30a4\u30eb\u3067\u3059\u3002\u5148\u306b\u5b57\u5e55\u3092\u751f\u6210\u3057\u3066\u5185\u5bb9\u3092\u78ba\u8a8d\u3057\u3066\u304f\u3060\u3055\u3044\u3002"
    ],
    "cove": "Screenly \u3068 Cove \u306e\u95a2\u4fc2",
    "overview": "Screenly \u306f\u5358\u4f53\u3067\u4f7f\u3048\u308b\u30aa\u30fc\u30d7\u30f3\u30bd\u30fc\u30b9\u306e Mac \u30a2\u30d7\u30ea\u3067\u3059\u3002Cove \u3084\u30a2\u30ab\u30a6\u30f3\u30c8\u304c\u306a\u304f\u3066\u3082\u3001\u53ce\u9332\u3001\u52d5\u753b\u306e\u8aad\u307f\u8fbc\u307f\u3001\u30c8\u30ea\u30df\u30f3\u30b0\u3001\u7121\u97f3\u30ab\u30c3\u30c8\u3001\u88c5\u98fe\u3001\u66f8\u304d\u51fa\u3057\u304c\u3067\u304d\u307e\u3059\u3002",
    "relation": "Cove \u306f\u540c\u3058\u30c1\u30fc\u30e0\u304c\u958b\u767a\u3059\u308b Mac \u7528\u306e AI \u30ef\u30fc\u30af\u30b9\u30da\u30fc\u30b9\u3067\u3001hicove.io \u304b\u3089\u30c0\u30a6\u30f3\u30ed\u30fc\u30c9\u3067\u304d\u307e\u3059\u3002Screenly \u306f Cove SDK \u3067\u540c\u3058 Mac \u4e0a\u306e Cove \u306b\u63a5\u7d9a\u3057\u3001\u5b57\u5e55\u3001AI \u30ab\u30c3\u30c8\u3001AI \u30ce\u30fc\u30c8\u3092\u751f\u6210\u3057\u307e\u3059\u3002\u30e2\u30c7\u30eb\u306f Screenly \u306b\u540c\u68b1\u3055\u308c\u3066\u3044\u306a\u3044\u305f\u3081\u3001Cove \u3067\u30a4\u30f3\u30b9\u30c8\u30fc\u30eb\u3057\u3066\u304f\u3060\u3055\u3044\u3002",
    "pair": [
      [
        "\u30e2\u30c7\u30eb\u3092\u7528\u610f",
        "\u540c\u3058 Mac \u3067 Cove \u3092\u958b\u304d\u3001\u300c\u3053\u306e Mac \u4e0a\u300d\u3067\u5b57\u5e55\u7528\u306e\u6587\u5b57\u8d77\u3053\u3057\u30e2\u30c7\u30eb\u3068\u3001\u30ab\u30c3\u30c8\u3084\u30ce\u30fc\u30c8\u7528\u306e\u30c1\u30e3\u30c3\u30c8\u30e2\u30c7\u30eb\u3092\u30a4\u30f3\u30b9\u30c8\u30fc\u30eb\u3057\u307e\u3059\u3002"
      ],
      [
        "\u30b3\u30fc\u30c9\u3092\u767a\u884c",
        "Cove \u306e\u300c\u8a2d\u5b9a \u2192 \u4e00\u822c \u2192 \u30c7\u30b9\u30af\u30c8\u30c3\u30d7\u30a2\u30d7\u30ea\u300d\u3067\u63a5\u7d9a\u540d\u3092 Screenly \u306b\u8a2d\u5b9a\u3057\u3001\u97f3\u58f0\u306e\u6587\u5b57\u8d77\u3053\u3057\u3092\u6709\u52b9\u306b\u3057\u3066\u30ef\u30f3\u30bf\u30a4\u30e0\u30b3\u30fc\u30c9\u3092\u767a\u884c\u3057\u307e\u3059\u3002"
      ],
      [
        "Screenly \u306b\u63a5\u7d9a",
        "Screenly \u306e\u300cCove \u306b\u63a5\u7d9a\u300d\u3067 5 \u5206\u4ee5\u5185\u306b\u30b3\u30fc\u30c9\u3092\u5165\u529b\u3057\u3001\u4e21\u65b9\u306e\u30e2\u30c7\u30eb\u3092\u9078\u3073\u307e\u3059\u3002\u5229\u7528\u4e2d\u306f Cove \u3092\u8d77\u52d5\u3057\u305f\u307e\u307e\u306b\u3057\u307e\u3059\u3002\u63a5\u7d9a\u306f Cove \u3067\u3044\u3064\u3067\u3082\u53d6\u308a\u6d88\u305b\u307e\u3059\u3002"
      ]
    ],
    "coveLinks": [
      "hicove.io \u3067 Cove \u3092\u5165\u624b \u2197",
      "Cove SDK \u3092\u898b\u308b \u2197"
    ],
    "dataTitle": "\u30d5\u30a1\u30a4\u30eb\u306e\u4fdd\u5b58\u5834\u6240",
    "dataText": "\u5143\u306e\u52d5\u753b\u306f ~/Movies/Screenly \u306b\u4fdd\u5b58\u3055\u308c\u307e\u3059\u3002\u30d1\u30b9\u3001\u5b57\u5e55\u3001\u30af\u30ea\u30c3\u30af\u5ea7\u6a19\u3001\u30ce\u30fc\u30c8\u306f ~/Library/Application Support/Screenly/Projects \u306b\u6697\u53f7\u5316\u3055\u308c\u3066\u3044\u306a\u3044 JSON \u3068\u3057\u3066\u4fdd\u5b58\u3055\u308c\u307e\u3059\u3002\u30a2\u30d7\u30ea\u3092\u524a\u9664\u3057\u3066\u3082\u30d5\u30a1\u30a4\u30eb\u306f\u6b8b\u308a\u307e\u3059\u3002",
    "downloadEnd": "Mac \u7248 Screenly \u3092\u5165\u624b"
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
