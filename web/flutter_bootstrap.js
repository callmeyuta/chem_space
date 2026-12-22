{{flutter_js}}
{{flutter_build_config}}

// Starts the app and moves the loading screen in index.html along with it:
// step 1 once the app's code has downloaded, step 2 once the drawing engine is ready.
// The screen fades out on the app's first frame (see index.html).
_flutter.loader.load({
  serviceWorkerSettings: {
    serviceWorkerVersion: {{flutter_service_worker_version}},
  },
  onEntrypointLoaded: async function (engineInitializer) {
    window.cspStage && window.cspStage(1);
    const appRunner = await engineInitializer.initializeEngine();
    window.cspStage && window.cspStage(2);
    await appRunner.runApp();
  },
});
