# Tiny Dream V2

---

## Goals:
- Make a rust server 
- Make a react SPA
- Add kratos authentication
- Have it store pictures
- Display pictures

~~# Starting dev processes: 
- react:    `cd client           ;   yarn dev`
- kratos:   `cd docker/kratos    ;   docker compose -f quickstart.yml up --build --force-recreate`
- minio:    `cd docker/minio     ;   docker compose up`
- `sea-orm-cli generate entity -v -o ./src/schema --with-serde=both -s "tnydrms"`~~


# Starting dev processes:
- react:    `cd client        ;   yarn dev`
- kratos:   `cd docker        ;   docker compose -f local_docker.yml up --build --force-recreate`


# URls
- minio's front end: http://127.0.0.1:9001/login

# Helpful setup/guides: 
- Auto-formatting xcode files: https://luisramos.dev/xcode-format-and-save
- Follow the tutorial in https://developer.apple.com/documentation/photokit/browsing_and_modifying_photo_albums

# Next steps: 
- Figure out how to show videos in the UICollectionView
- Figure out how to play videos in DetailedImageView
- Figure out what metadata is/isn't being sent in the original files
- Figure out how to send videos as well
- Add image table in SQL db. Should have the columns: 
    - filepath (stores the original path from the sending device)
    - if backed up to blob server
    - the file name used to save the photo in FileServer (and possibly the blob server)


## After the next steps: 
- Figure out background jobs and mass sending to server
- Figure out Core Data to keep track of what was backed up already

## iOS app "nice to haves":
- Swipe left/right in DetailedImageView for next/prev image



// TODO: tmr:
/// 1. figure out how to fetch videos as videos (not as images)
/// 2. Figure out if it's possible to fetch the original data for the PHAsset
/// 3. figure out how to send an image and it's metadata to server
        