{{flutter_js}}
{{flutter_build_config}}

window.addEventListener('flutter-first-frame', () => {
  document.getElementById('startup-status')?.remove();
}, { once: true });

function showStartupError(error) {
  console.error('Doorsy startup failed:', error);
  const status = document.getElementById('startup-status');
  if (status) {
    status.textContent = 'Unable to load Doorsy. Refresh to try again.';
  }
}

_flutter.loader.load({
  onEntrypointLoaded: async (engineInitializer) => {
    try {
      const appRunner = await engineInitializer.initializeEngine();
      await appRunner.runApp();
    } catch (error) {
      showStartupError(error);
    }
  },
}).catch(showStartupError);
