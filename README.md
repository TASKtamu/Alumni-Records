# TASK-501

Alumni tracking application for TASK Consulting, built with Ruby on Rails and PostgreSQL.

## Running this locally

Everyone runs the app inside the class Docker image, so you don't need Ruby or PostgreSQL installed on your own machine.

### 1. One time setup

**Already have a container from an earlier class Docker lab?** You don't need a new one — just
mount this repo's parent folder into it (or confirm it's already mounted), then skip to step 2.
Run `docker ps -a` to see your container's name; it's probably a random two-word name like
`ecstatic_keldysh`, not `task501`. Use your own container's name everywhere below instead of
`task501` — the name itself doesn't matter, everyone can use a different one.

Starting fresh:

1. Install [Docker Desktop](https://www.docker.com/products/docker-desktop/) and make sure it's running.
2. Clone this repo somewhere on your machine, for example `C:\csce431\TASK-501`.
3. Pull the class image and start a container, mounting your clone into it:

   ```
   docker pull paulinewade/csce431:sp26v1
   docker run -d -p 3000:3000 -v <path-to-your-csce431-folder>:/csce431 --name task501 paulinewade/csce431:sp26v1
   ```

   Replace `<path-to-your-csce431-folder>` with the folder that contains this repo (for example
   `C:\csce431`, not the `TASK-501` folder itself). `--name task501` is just a suggested label —
   name it whatever you like, or leave out `--name` entirely and Docker will pick a random one
   for you.

### 2. Every time you work on the app

Open a shell inside the container (substitute your own container's name for `task501`):

```
docker exec -it <container name> bash
```

(If the container isn't running, start it first with `docker start <container name>`.)

Then, inside the container:

```
cd /csce431/TASK-501
bundle install
bundle exec rails db:create db:migrate db:seed
bundle exec rails server -b 0.0.0.0
```

Open `http://localhost:3000` in your browser.

- `-b 0.0.0.0` is required — without it, the server only accepts connections from inside the
  container and your browser won't be able to reach it.
- Always run `bundle exec rails ...`, not `rails ...` or `bin/rails ...` — the container has
  more than one Rails version installed, and `bundle exec` makes sure you use the one this
  project's `Gemfile.lock` expects.
- Run `bundle exec rails db:migrate db:seed` again any time you pull new migrations, so your
  local database and sample data stay up to date. Open a second terminal
  (`docker exec -it <container name> bash`) to run this while the server is running in the first one.

### Notes

- Each teammate's database is local to their own container — running the app locally will
  never show you a teammate's data. `db:seed` gives everyone the same starting sample data.
- If you restart your computer, Docker Desktop restarts the container automatically. You'll
  just need to `docker exec` back in and start the Rails server again.

## Branch workflow

- Branch off `main` using the Jira story key, e.g. `T5-4-view-task-alumni-record`.
- Open a pull request into `main` when the story is ready for review.
- Get at least one teammate's review and a passing CI check before merging.
