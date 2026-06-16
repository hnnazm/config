local homebrew = os.getenv('HOMEBREW_PREFIX') or '/opt/homebrew'

return {
  cmd_env = {
    JAVA_HOME = homebrew .. '/opt/openjdk@25',
  },
}
