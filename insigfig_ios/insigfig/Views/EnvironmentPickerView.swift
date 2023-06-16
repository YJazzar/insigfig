//
//  EnvironmentPickerView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 6/15/23.
//

import SwiftUI

struct EnvironmentPickerView: View {
    @EnvironmentObject var userSettings: UserSettings

    var body: some View {
        Section("Environment") {
            Picker("Environment", selection: self.$userSettings.serverEnvId) {
                ForEach(EnvironmentManager.EnvList, id: \.EnvironmentId) { env in
                    Text(env.EnvironmentName)
                }
            }.pickerStyle(SegmentedPickerStyle())
        }
    }
}

struct EnvironmentPickerView_Previews: PreviewProvider {
    static var previews: some View {
        EnvironmentPickerView()
            .addMockEnvObjects(skipMockingData: true)
    }
}
