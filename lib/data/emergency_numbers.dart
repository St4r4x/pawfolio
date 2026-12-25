/// Numbers for France, each compared with the site of whoever answers.
const emergencyNumbersCheckedOn = 'décembre 2026';

/// Finds the vet on duty from a postcode. No list of them is published anywhere, for an app
/// to read: this private service, or the answering machine of one's own vet, is how to know.
/// It covers about half of France, and tells whoever calls from elsewhere.
const onCallVets = (
  name: 'Urgences vétérinaires',
  details: [
    'Appel gratuit. Donne ton code postal : on te passe un véto de garde.',
    "Service privé, qui ne couvre pas encore toute la France.",
  ],
  phone: '3115',
);

/// The two centers that answer pet owners.
const poisonCenters = [
  (
    name: 'Centre antipoison de Lyon',
    fullName: 'CNITV, école vétérinaire VetAgro Sup',
    phone: '04 78 87 10 40',
  ),
  (
    name: 'Centre antipoison de Nantes',
    fullName: 'CAPAE-Ouest, école vétérinaire Oniris',
    phone: '02 40 68 77 39',
  ),
];

/// Whether they answer at that time: every day from 8:30 to midnight.
bool poisonCentersAnswer(DateTime now) => now.hour > 8 || (now.hour == 8 && now.minute >= 30);
