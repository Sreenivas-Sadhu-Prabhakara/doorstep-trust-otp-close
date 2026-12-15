/// The sentences this app is not allowed to soften.
///
/// Every claim here is load-bearing for somebody's safety: the person reading
/// the card is deciding whether to open their door to a stranger. They are kept
/// in one file, as constants, so a screen cannot quietly reword one, and
/// `test/disclosures_test.dart` asserts both that they say what they must and
/// that the banned words never appear anywhere in `lib/`.
///
/// Every string is ASCII on purpose - see `test/ascii_strings_test.dart`.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

/// Words this app must never use about the identity card, anywhere in `lib/`.
///
/// Each one claims that a human being was authenticated. This tool authenticates
/// nobody. It repeats what the firm typed in.
const List<String> bannedIdentityPhrases = <String>[
  'verified identity',
  'identity verified',
  'identity assurance',
  'identity assured',
  'verified technician',
  'technician verified',
  'identity confirmed',
  'confirmed identity',
  'verified person',
  'background verified',
  'police verified',
  'kyc verified',
];

/// The headline on the customer's card. Deliberately flat.
const String kCardHeadline = 'Who the firm says is coming';

/// What the card does prove. First thing on the customer's screen.
const String kIdentityProves =
    'This card shows what the service firm entered: the name, photo and ID '
    'number of the person they say they assigned to your visit.';

/// What the card does NOT prove. Immediately after it, same size, not folded
/// away behind a "more" link.
const String kIdentityDoesNotProve =
    'It does not prove that the person at your door is that person. This app '
    'runs no face check, no fingerprint check and no background check, and it '
    'has no way to contact the firm to ask. Nobody has been checked against an '
    'official record.';

/// The instruction that follows from the two above.
const String kCompareYourself =
    'Compare the photo with the person in front of you yourself, before you '
    'open the door. If the face, the name or the ID number does not match, do '
    'not let them in. Ask them to wait outside and call the firm on the number '
    'you already have - not a number they give you.';

/// Said on the card, so a card with no photo cannot be read as a card with one.
const String kNoPhotoOnCard =
    'The firm did not attach a photo to this card. There is nothing to compare '
    'a face against, so treat this card as a name and nothing more.';

/// Live location. The app must not imitate this; it points at the real thing.
const String kLiveLocationHeadline = 'Tell someone where you are';

const String kLiveLocationWhyNotHere =
    'This app cannot share your live location with anyone. Live sharing needs a '
    'server that keeps updating a map for the other person, and this app has no '
    'server and makes no network calls at all. A location shown by an app that '
    'cannot refresh it is worse than none, because the person watching it '
    'believes it is current.';

const String kLiveLocationUsePhone =
    'Your phone already does this properly, and it keeps working after you put '
    'it in your pocket. Start it before the technician arrives:';

/// Steps for the two platforms, by their real feature names.
const List<String> kLiveLocationSteps = <String>[
  'WhatsApp: open the chat with the person you want watching, tap the '
      'attachment (+) button, tap Location, then Share live location, and pick '
      'how long for.',
  'Google Maps (Android and iPhone): tap your profile picture, tap Location '
      'sharing, then New share, and choose the person and how long for.',
  'iPhone, Find My: open Find My, tap People, tap Start Sharing Location, pick '
      'the person, and choose how long for.',
  'Any phone: a call left connected to someone you trust needs no app at all.',
];

/// The OTP, explained on the firm's side.
const String kOtpWhatItIs =
    'A six-digit code for this one visit. It goes to the customer, never to the '
    'technician. The technician can only type in what the customer reads out.';

/// The honest limit of the close. Shown wherever a close is displayed.
const String kOtpCloseProves =
    'A matched code shows that somebody at the premises gave the technician the '
    'code at that time. It does not show that the work was done, that it was '
    'done well, or that the person who read out the code was the customer.';

/// What the hash chain catches, and what it does not. Trap 5 and trap 13.
const String kChainProves =
    'Every event is sha256-hashed together with the hash of the event before '
    'it, so altering, dropping or reordering a stored event breaks the chain, '
    'and Check the chain names the event where it breaks.';

const String kChainDoesNotProve =
    'The chain shows only that this file has not been altered since it was '
    'written on this device. It does not show that an event was true when it '
    'was written, it does not stop a false event being written in the first '
    'place, and it is not a signature - there is no outside party holding a '
    'copy, so a register deleted and started again leaves no gap to find.';

/// Recording time versus asserted time. Trap 4.
const String kTimesAreSeparate =
    'Recorded is the clock on this device when the event was written. Stated is '
    'what somebody typed in as the time it happened. They are kept apart and '
    'shown apart, and the device clock can itself be wrong or changed.';

/// Why no event can be edited or deleted. Trap 4.
const String kAppendOnly =
    'Nothing here can be edited or deleted. A mistake is fixed by adding a '
    'correction that names the event it supersedes; both stay visible.';

/// Where the data is and who can read it. Trap 9.
const String kDataStaysHere =
    'Photos, ID numbers, addresses and visit times stay in this app on this '
    'device. The app makes no network call of any kind, has no account and no '
    'server, and sends nothing anywhere. Anyone who can unlock this device, or '
    'who restores its backup, can read all of it.';

/// What the firm hands the technician, and what it leaves out.
const String kAssignmentLeavesOutCode =
    'The handout carries the customer, the address and the time window. It '
    'carries no code and nothing a code could be worked out from.';

/// Why the technician's app will not say whether a code was right.
const String kTechnicianCannotJudge =
    'This app cannot tell you whether the code is right. To do that it would '
    'have to hold something to check it against, and a six-digit code behind '
    'any local check is guessed instantly by whoever holds this phone. It '
    'records what you typed; the office compares it against the code it issued.';

/// Said at the moment a close report is produced.
const String kCloseIsProvisional =
    'This is not a completed visit yet. It is a submitted code waiting for the '
    'office to check it.';

/// The sentence a "no code" close gets, everywhere it appears.
const String kClosedWithoutCodeMeaning =
    "Closed without a code. The reason recorded is the technician's own "
    'account of it, and nobody has checked it. This is not a completed visit.';
