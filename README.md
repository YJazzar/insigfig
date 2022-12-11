# Tiny Dream V2

## Goals:
- Make a rust server 
- Make a react SPA
- Add kratos authentication
- Have it store pictures
- Display pictures


# Starting dev processes: 
- react:    cd client           ;   yarn dev
- kratos:   cd docker/kratos    ;   docker compose -f quickstart.yml up --build --force-recreate
- minio:    cd docker/minio     ;   docker compose up

# URls
- minio's front end: http://127.0.0.1:9001/login

# Helpful setup: 
Auto-formatting xcode files: https://luisramos.dev/xcode-format-and-save

# Next steps: 
- Store the session token in permanent storage and retrieve when the app is opened
    - Also store username in case user gets logged out
    - Update: Figured out the code, now just need to make it more fleshed out (update creds when needed, auto login on start, etc.)
- Figure out how to use UIKit
- Follow the tutorial in https://developer.apple.com/documentation/photokit/browsing_and_modifying_photo_albums

  
        // TODO: tmr:
        /// 1. figure out how to fetch videos as videos (not as images)
        /// 2. Figure out if it's possible to fetch the original data for the PHAsset
        /// 3. figure out how to send an image and it's metadata to server
        