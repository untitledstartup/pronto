module Pronto
  class Message
    attr_reader :path, :line, :level, :msg, :runner

    LEVELS = %i[info warning error fatal].freeze

    def initialize(path, line, level, msg, commit_sha = nil, runner = nil)
      unless LEVELS.include?(level)
        raise ::ArgumentError, "level should be set to one of #{LEVELS}"
      end

      @path = path
      @line = line
      @level = level
      @msg = msg
      @runner = runner
      @commit_sha = commit_sha
    end

    # Derived from the line's blame only on first use: blame walks the file's
    # full history (very slow on large repositories via libgit2), and not
    # every formatter displays a commit SHA, so it must never be computed
    # for messages whose consumers do not ask for it.
    def commit_sha
      @commit_sha ||= line.commit_sha if line
      @commit_sha
    end

    def full_path
      repo.path.join(path) if repo
    end

    def repo
      line.patch.repo if line
    end

    def ==(other)
      comparison_attributes.all? do |attribute|
        send(attribute) == other.send(attribute)
      end
    end

    alias eql? ==

    def hash
      comparison_attributes.reduce(0) do |hash, attribute|
        hash ^ send(attribute).hash
      end
    end

    def to_h
      hash = {
        path: path,
        line: line,
        level: level,
        msg: msg,
        runner: @runner && @runner.title
      }
      # commit_sha may blame the line to derive itself (expensive on large
      # repositories), so it materializes only when a consumer — e.g. a
      # custom `%{commit_sha}` message format — actually reads the key.
      # Unknown keys still raise, matching plain-hash behavior under format.
      hash.default_proc = lambda do |h, key|
        raise KeyError, "key not found: #{key.inspect}" unless key == :commit_sha

        h[key] = commit_sha
      end
      hash
    end

    private

    def comparison_attributes
      line ? %i[path msg level line] : %i[path msg level commit_sha]
    end
  end
end
