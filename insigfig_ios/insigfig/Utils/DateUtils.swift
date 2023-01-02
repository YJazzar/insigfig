//
//  DateUtils.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 11/24/22.
//

import Foundation

class DateUtils {
    private static let dateFormatter = DateUtils.initDateFormatter()

    /**
     * Given a date in the format of `yyyy-MM-dd'T'HH:mm:ss.SSSSSSSSZ`, returns the date object
     * So far, confirmed that Kratos sends DateTime in this format
     */
    static func getDateFromStr(_ dateStr: String) -> Date? {
        return DateUtils.dateFormatter.date(from: dateStr)
    }

    static func getDateAsStr(_ date: Date) -> String {
        return DateUtils.dateFormatter.string(from: date)
    }

    /**
     * Given a date, formats it like this:
     * `December 25, 2019 at 7:00:00 AM`
     */
    static func prettyPrintDate(_ date: Date) -> String {
        // DateFormatter Part
        let formatter = DateFormatter()
        formatter.dateStyle = .long
        formatter.timeStyle = .long

        return formatter.string(from: date)
    }

    static func initDateFormatter() -> DateFormatter {
        let dateFormatter = DateFormatter()
        dateFormatter.locale = Locale(identifier: "en_US_POSIX") // set locale to reliable US_POSIX
        dateFormatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSSSSZ"
        return dateFormatter
    }
}
