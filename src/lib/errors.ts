/**
 * The one place that turns a database error into words for a person.
 *
 * Posting functions raise `CODE: detail`. The code never changes once used;
 * the detail is for logs and is never shown. A code with no entry here, or an
 * error with no code at all, gets the general message, so a raw database
 * error can never reach the screen.
 */
import type { Locale } from "./i18n/config";

type Message = Record<Locale, string>;

export const errorMessages = {
  // Permission and lookup
  NOT_ALLOWED: {
    en: "You do not have permission to do this.",
    hi: "आपको यह काम करने की अनुमति नहीं है।",
  },
  NOT_FOUND: {
    en: "This record was not found. It may have been removed.",
    hi: "यह रिकॉर्ड नहीं मिला। हो सकता है इसे हटा दिया गया हो।",
  },
  NO_ACTIVE_COMPANY: {
    en: "Choose a company to work in. If you already have, you may no longer be a member of it.",
    hi: "काम करने के लिए कंपनी चुनें। अगर पहले से चुनी है, तो हो सकता है अब आप उसके सदस्य न हों।",
  },
  COMPANY_READ_ONLY: {
    en: "This company is in view-only mode. You can view and export, but not add or change anything.",
    hi: "यह कंपनी अभी सिर्फ़ देखने के मोड में है। आप देख और एक्सपोर्ट कर सकते हैं, पर कुछ जोड़ या बदल नहीं सकते।",
  },
  MODULE_OFF: {
    en: "This part of the system is not switched on for your company.",
    hi: "सिस्टम का यह हिस्सा आपकी कंपनी के लिए चालू नहीं है।",
  },

  // Document state
  NOT_DRAFT: {
    en: "Only a draft can be posted. This one is already posted or cancelled.",
    hi: "सिर्फ़ ड्राफ्ट पोस्ट किया जा सकता है। यह पहले ही पोस्ट या रद्द हो चुका है।",
  },
  NOT_POSTED: {
    en: "Only a posted document can be cancelled.",
    hi: "सिर्फ़ पोस्ट किया हुआ दस्तावेज़ रद्द किया जा सकता है।",
  },
  DOC_LOCKED: {
    en: "A posted or cancelled document cannot be changed. Cancel it and make a new one.",
    hi: "पोस्ट या रद्द किया हुआ दस्तावेज़ बदला नहीं जा सकता। इसे रद्द करके नया बनाएँ।",
  },
  REASON_REQUIRED: {
    en: "Give a reason for cancelling.",
    hi: "रद्द करने का कारण लिखें।",
  },
  NO_LINES: {
    en: "Add at least one line before posting.",
    hi: "पोस्ट करने से पहले कम से कम एक लाइन जोड़ें।",
  },
  ZERO_TOTAL: {
    en: "The total must be above zero. Check the quantities and rates.",
    hi: "कुल रकम शून्य से ज़्यादा होनी चाहिए। मात्रा और दर जाँचें।",
  },
  OPENING_HAS_LINES: {
    en: "An opening bill carries only its total. Remove the lines.",
    hi: "ओपनिंग बिल में सिर्फ़ कुल रकम होती है। लाइनें हटा दें।",
  },

  // Dates and periods
  FUTURE_DATE: {
    en: "The date cannot be after today.",
    hi: "तारीख आज के बाद की नहीं हो सकती।",
  },
  BACKDATE_LIMIT: {
    en: "This date is too far back. Ask the Owner to post it.",
    hi: "यह तारीख बहुत पुरानी है। मालिक से पोस्ट करवाएँ।",
  },
  PERIOD_LOCKED: {
    en: "This month is locked. Ask the Owner to unlock it, or use a date in an open month.",
    hi: "यह महीना लॉक है। मालिक से खुलवाएँ, या खुले महीने की तारीख चुनें।",
  },
  YEAR_CLOSED: {
    en: "This financial year is closed.",
    hi: "यह वित्तीय वर्ष बंद हो चुका है।",
  },
  NO_FINANCIAL_YEAR: {
    en: "No financial year covers this date. Add the year in Settings.",
    hi: "इस तारीख के लिए कोई वित्तीय वर्ष नहीं बना है। सेटिंग्स में वर्ष जोड़ें।",
  },
  PAYROLL_LOCKED: {
    en: "Payroll for that month is approved. Pay the correction as an arrear.",
    hi: "उस महीने का वेतन मंज़ूर हो चुका है। सुधार की रकम बकाया (एरियर) के रूप में दें।",
  },

  // Parties and items
  PARTY_INACTIVE: {
    en: "This customer or supplier is inactive.",
    hi: "यह ग्राहक या सप्लायर निष्क्रिय है।",
  },
  WRONG_PARTY_ROLE: {
    en: "This party cannot be used here. Check whether it is marked as a customer or a supplier.",
    hi: "यह पार्टी यहाँ इस्तेमाल नहीं हो सकती। जाँचें कि यह ग्राहक के रूप में दर्ज है या सप्लायर के रूप में।",
  },
  CREDIT_LIMIT: {
    en: "This bill would take the customer over their credit limit.",
    hi: "इस बिल से ग्राहक की उधार सीमा पार हो जाएगी।",
  },
  ITEM_INACTIVE: {
    en: "One of the items is inactive.",
    hi: "इनमें से एक आइटम निष्क्रिय है।",
  },
  WRONG_UNIT: {
    en: "Sell each item in its stock unit. Check the unit on every line.",
    hi: "हर आइटम उसकी स्टॉक इकाई में ही बेचें। हर लाइन की इकाई जाँचें।",
  },
  QTY_DECIMALS: {
    en: "A quantity has more decimal places than its unit allows.",
    hi: "एक मात्रा में उसकी इकाई की सीमा से ज़्यादा दशमलव अंक हैं।",
  },

  // GST and company setup
  NON_GST_REASON_REQUIRED: {
    en: "Choose a reason for a non-GST bill.",
    hi: "बिना GST के बिल के लिए कारण चुनें।",
  },
  COMPANY_NOT_REGISTERED: {
    en: "A GST bill needs a GST-registered company. Check the company profile in Settings.",
    hi: "GST बिल के लिए कंपनी का GST में पंजीकृत होना ज़रूरी है। सेटिंग्स में कंपनी की जानकारी जाँचें।",
  },
  NO_COMPANY: {
    en: "Set up the company profile in Settings first.",
    hi: "पहले सेटिंग्स में कंपनी की जानकारी भरें।",
  },
  ALREADY_SET_UP: {
    en: "This company already has its starter data.",
    hi: "इस कंपनी का शुरुआती डेटा पहले से बना हुआ है।",
  },
  NO_NUMBER_SERIES: {
    en: "No number series is set up for this document. Add it in Settings.",
    hi: "इस दस्तावेज़ के लिए नंबर सीरीज़ नहीं बनी है। सेटिंग्स में जोड़ें।",
  },
  DOC_NO_TOO_LONG: {
    en: "The document number would be longer than 16 characters. Shorten the series prefix in Settings.",
    hi: "दस्तावेज़ नंबर 16 अक्षरों से लंबा हो जाएगा। सेटिंग्स में सीरीज़ का प्रीफ़िक्स छोटा करें।",
  },

  // What blocks cancelling a sales invoice
  HAS_RECEIPTS: {
    en: "Receipts are set against this bill. Remove them from the bill first.",
    hi: "इस बिल के सामने प्राप्तियाँ दर्ज हैं। पहले उन्हें बिल से हटाएँ।",
  },
  HAS_WRITE_OFF: {
    en: "An amount on this bill has been written off, so it cannot be cancelled.",
    hi: "इस बिल की कुछ रकम बट्टे खाते में डाली जा चुकी है, इसलिए इसे रद्द नहीं किया जा सकता।",
  },
  HAS_DISPATCH: {
    en: "Goods on this bill have been dispatched. Cancel the dispatch or return the goods first.",
    hi: "इस बिल का माल भेजा जा चुका है। पहले डिस्पैच रद्द करें या माल वापस लें।",
  },
  HAS_RETURNS: {
    en: "This bill has a credit note against it, so it cannot be cancelled.",
    hi: "इस बिल के सामने क्रेडिट नोट बना है, इसलिए इसे रद्द नहीं किया जा सकता।",
  },

  // Guards that a screen should never trip. They mean a fault in the app.
  USE_POST_FUNCTION: {
    en: "This change is blocked by a safety rule. Nothing was saved. Please tell the administrator.",
    hi: "यह बदलाव सुरक्षा नियम से रुका है। कुछ भी सेव नहीं हुआ। कृपया एडमिन को बताएँ।",
  },
  APPEND_ONLY: {
    en: "This change is blocked by a safety rule. Nothing was saved. Please tell the administrator.",
    hi: "यह बदलाव सुरक्षा नियम से रुका है। कुछ भी सेव नहीं हुआ। कृपया एडमिन को बताएँ।",
  },
} satisfies Record<string, Message>;

export type ErrorCode = keyof typeof errorMessages;

const general: Message = {
  en: "Something went wrong and nothing was saved. Please try again. If it happens again, tell the administrator.",
  hi: "कुछ गड़बड़ हुई और कुछ भी सेव नहीं हुआ। दोबारा कोशिश करें। फिर भी ऐसा हो तो एडमिन को बताएँ।",
};

function textOf(error: unknown): string {
  if (typeof error === "string") return error;
  if (error && typeof error === "object" && "message" in error) {
    const { message } = error as { message: unknown };
    if (typeof message === "string") return message;
  }
  return "";
}

/** The code at the start of a database error, or `null` if it carries none. */
export function errorCode(error: unknown): string | null {
  const match = /^([A-Z][A-Z0-9_]*):/.exec(textOf(error).trim());
  return match ? match[1] : null;
}

function isKnown(code: string | null): code is ErrorCode {
  return code !== null && Object.hasOwn(errorMessages, code);
}

/**
 * Words to show for an error. `code` is safe to print beside the message as a
 * reference; the database's own detail is never returned.
 */
export function explainError(
  error: unknown,
  locale: Locale,
): { code: string | null; message: string } {
  const code = errorCode(error);
  if (isKnown(code)) {
    return { code, message: errorMessages[code][locale] };
  }
  return { code, message: general[locale] };
}
