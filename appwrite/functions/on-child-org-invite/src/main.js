const { Client, TablesDB } = require('node-appwrite');
const { sendToUsers } = require('./fcm');
const { withSettingOn } = require('./notification-settings');

const DB_ID = 'guardian';

module.exports = async ({ req, res, log, error }) => {
  const client = new Client()
    .setEndpoint(process.env.APPWRITE_ENDPOINT)
    .setProject(process.env.APPWRITE_FUNCTION_PROJECT_ID)
    .setKey(process.env.APPWRITE_API_KEY);

  const db = new TablesDB(client);

  const consent = req.body;
  if (!consent || !consent.$id) {
    error('No document in payload');
    return res.empty();
  }

  const { parentUids, childName, orgName } = consent;
  if (!parentUids || parentUids.length === 0) {
    log('No parentUids, skipping');
    return res.empty();
  }

  const notifyUids = await withSettingOn(db, parentUids, 'memberInvites');
  await sendToUsers(
    db,
    notifyUids,
    'Einwilligung erforderlich',
    `${orgName ?? 'Eine Organisation'} möchte ${childName ?? 'dein Kind'} einladen. Tippe um zu entscheiden.`,
    { type: 'org_invite_consent', consentId: consent.$id },
    log,
    error,
  );

  log(`on-child-org-invite: notified ${notifyUids.length} parent(s) for consent ${consent.$id}`);
  return res.empty();
};
