{{flutter_js}}
{{flutter_build_config}}

_flutter.loader.load({
  config: {
    // Load CanvasKit from the app's own canvaskit/ folder instead of
    // www.gstatic.com, so the web app starts without internet.
    canvasKitBaseUrl: "canvaskit/",
  },
  serviceWorkerSettings: {
    serviceWorkerVersion: {{flutter_service_worker_version}},
  },
});
