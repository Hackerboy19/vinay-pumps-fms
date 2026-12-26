import type { Dictionary } from "./en";

/** Hindi wording. To be read once by a Hindi speaker at the factory before go-live. */
export const hi: Dictionary = {
  app: {
    company: "Vinay Pumps India",
    tagline: "फैक्ट्री प्रबंधन",
    title: "Vinay Pumps फैक्ट्री प्रबंधन सिस्टम",
    description:
      "बिक्री, खरीद, स्टॉक, उत्पादन, हाज़िरी और वेतन, रोज़ के खर्च, रखरखाव, नकद और बैंक।",
  },
  shell: {
    mainMenu: "मुख्य मेनू",
    openMenu: "मेनू खोलें",
    closeMenu: "मेनू बंद करें",
    language: "भाषा",
    noData: "अभी डेटा नहीं",
    noDataHint: "यह संस्करण अभी डेटाबेस से जुड़ा नहीं है।",
    notBuilt: "यह स्क्रीन अभी बनी नहीं है।",
    plannedIn: "यह इस चरण में बनेगी:",
    notFoundTitle: "पेज नहीं मिला",
    notFoundBody: "यह पेज मौजूद नहीं है। किसी सेक्शन में जाने के लिए मेनू का उपयोग करें।",
    backToDashboard: "डैशबोर्ड पर जाएँ",
  },
  groups: {
    trade: "व्यापार",
    factory: "फैक्ट्री",
    people_money: "कर्मचारी और पैसा",
    control: "नियंत्रण",
  },
  sections: {
    dashboard: {
      title: "डैशबोर्ड",
      summary:
        "बिक्री, बकाया रकम, स्टॉक की चेतावनियाँ और रुकी हुई मंज़ूरियाँ; हर कार्ड अपनी सूची खोलता है।",
    },
    sales: {
      title: "बिक्री",
      summary: "बिल (GST के साथ या बिना), ग्राहकों से मिली रकम और डिस्पैच।",
    },
    purchases: {
      title: "खरीद",
      summary: "सप्लायर के बिल और भुगतान।",
    },
    stock: {
      title: "स्टॉक",
      summary: "मौजूदा स्टॉक और पहले-आया-पहले-गया (FIFO) लॉट।",
    },
    production: {
      title: "उत्पादन",
      summary: "उत्पादन बैच: लगा हुआ माल और बने हुए पंप।",
    },
    maintenance: {
      title: "रखरखाव",
      summary: "मशीनें, सर्विस का शेड्यूल और मरम्मत के काम।",
    },
    people: {
      title: "कर्मचारी",
      summary: "शिफ्ट के साथ हाज़िरी और हर महीने का वेतन।",
    },
    expenses: {
      title: "दैनिक खर्च",
      summary: "रोज़ के खर्च: जल्दी जोड़ें, मंज़ूरी और दिन बंद करना।",
    },
    cash_bank: {
      title: "नकद और बैंक",
      summary: "बैलेंस, हर खाते की बही और ट्रांसफर।",
    },
    reports: {
      title: "रिपोर्ट",
      summary: "महीने का लाभ-हानि, GST रजिस्टर, बकाया की उम्र और स्टॉक का मूल्य।",
    },
    settings: {
      title: "सेटिंग्स",
      summary:
        "कंपनी की जानकारी, उपयोगकर्ता और भूमिकाएँ, नंबर सीरीज़, वित्तीय वर्ष और महीने का लॉक।",
    },
  },
  phases: {
    0: "चरण 0: शुरुआती तैयारी",
    1: "चरण 1: पैसों का हिसाब",
    2: "चरण 2: स्टॉक और उत्पादन",
    3: "चरण 3: कर्मचारी और रखरखाव",
    4: "चरण 4: रिपोर्ट और जाँच",
  },
};
