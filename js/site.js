// ClawCrew: enlace de App Store.
// Cuando la app de iPhone y Apple Watch esté publicada, pega aquí la URL y listo:
//   ios: 'https://apps.apple.com/app/idXXXXXXXXXX'
// (La app de Mac se descarga directo del último release en GitHub; ese enlace ya está en el HTML.)
const STORE_URL = {
  ios: ''
};

(function () {
  var es = (document.documentElement.lang || '').indexOf('es') === 0;
  var LIVE = es ? 'Descárgala en' : 'Download on the';

  document.querySelectorAll('[data-store]').forEach(function (a) {
    var url = STORE_URL[a.dataset.store];
    var kicker = a.querySelector('.store-kicker');
    if (url) {
      a.href = url;
      a.removeAttribute('aria-disabled');
      a.classList.remove('soon');
      if (kicker) kicker.textContent = LIVE;
    } else {
      a.setAttribute('aria-disabled', 'true');
      a.addEventListener('click', function (e) { e.preventDefault(); });
    }
  });
})();
