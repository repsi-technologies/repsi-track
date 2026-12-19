// Group invite page (ADR-021): shows the code after the # and hands it to the
// app. Talks to no server.
const $ = (id) => document.getElementById(id);

function show() {
  const code = decodeURIComponent(location.hash.slice(1)).toUpperCase();
  const ok = /^[0-9A-Z]{8}$/.test(code);
  $('invite').hidden = !ok;
  $('title').textContent = ok ? 'Ride with a group' : 'This invite is incomplete';
  $('detail').textContent = ok
    ? 'You’re invited to a group on REPSI TRACK. Members see each other live on the map while they ride.'
    : 'Ask for it again, and open the whole link.';
  if (!ok) return;
  $('code').textContent = code;
  $('open').href = `app.repsi.track://join/${code}`;
}

$('code').addEventListener('click', async () => {
  try {
    await navigator.clipboard.writeText($('code').textContent);
    $('copied').textContent = 'Code copied.';
  } catch {
    $('copied').textContent = 'Copying didn’t work here. Type the code under Groups in the app.';
  }
});
addEventListener('hashchange', show);
show();
