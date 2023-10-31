//
//  EnvironmentPickerView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 6/15/23.
//

import SwiftUI

struct EnvironmentPickerView: View {
    @EnvironmentObject var userSettings: UserSettings
    @EnvironmentObject var envManager: EnvironmentManager
    @EnvironmentObject var syncContext: SyncContext

    private var selectedEnvId: Binding<Int> {
        Binding(
            get: { self.envManager.activeEnvironmentId },
            set: { self.syncContext.trySwitchEnvironment(oldServerId: self.envManager.activeEnvironmentId, newServerId: $0) }
        )
    }

    var body: some View {
        Section("Environment") {
            Picker("Environment", selection: self.selectedEnvId) {
                ForEach(Array(EnvironmentManager.EnvList.keys), id: \.self) { envId in
                    if let env = EnvironmentManager.EnvList[envId] {
                        Text(env.environmentName)
                    }
                }
            }
        }
    }
}

struct EnvironmentPickerView_Previews: PreviewProvider {
    static var previews: some View {
        EnvironmentPickerView()
            .addMockEnvObjects(skipMockingData: true)
    }
}
