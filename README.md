# git-mirror-sync

## Why This Exists
A git repo owner might want to git track some artifacts which are not supposed to be part of a public repository.  
This project suggests a workflow in which the owner tracks everything in a private repository and publishes a partial mirror in a public repository, in which some directories are excluded.  
It uses git-filter-repo under the hood and provides configuration tools.  

## Directory Structure

```
git-mirror-sync/
    docker-compose.yml
    Dockerfile
    workspace/
        sync-mirror.sh
        projects/
            project-a/
                config.env
                exclude-paths.txt
                rename-paths.txt
            project-b/
                config.env
                exclude-paths.txt
                rename-paths.txt
```

## Set Up Sync for a Repository

### GitHub:
1. The private source repository is assumed to already exist.
2. Create a new empty public repository to serve as a mirror. 
3. Procure tokens for programmatic access to both repositories: 
`Settings - Developper Settings - Personal access tokens - Fine-grained tokens - Generate new token - Only select repositories` ->  
  - For source repository: Set permissions to Contents, Read-only.
  - For mirror repository: Set permissions to Contents, Read and write.

### Local:
1. Build a docker container if setting up for the first time:
```
docker compose build mirror-sync
```
2. Create a new directory in `workspace/projects` named after the repository, e.g. `project-example`.
3. Create a `config.env` file, fill values for `TOKEN_SOURCE`, `TOKEN_MIRROR`, `SOURCE_REPO`, `MIRROR_REPO` ([example](/workspace/projects/project-example/config.env)). 
4. Insert lines for paths to exclude in the mirror repository in `exclude-paths.txt` ([example](/workspace/projects/project-example/exclude-paths.txt)).
5. Optionally, insert lines for paths to rename in the mirror repository in `rename-paths.txt` ([example](/workspace/projects/project-example/rename-paths.txt)). 


## Run Sync for a Repository

For a dry-run (nothing is getting pushed):
```
docker compose run --rm mirror-sync <project-a> --dry-run
```

For a final run:
```
docker compose run --rm mirror-sync <project-a>
```
