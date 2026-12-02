#!/bin/bash
# Graph-RAG - Keycloak start-up (mounted read-only, run as the entrypoint).
#
#  - Without KC_BOOTSTRAP_ADMIN_PASSWORD (every start after the first one),
#    Keycloak refuses a bootstrap user name alone: both are dropped.
#  - With it, once Keycloak answers:
#     * the master realm's sign-in is moved to the admin address
#       (KC_HOSTNAME_ADMIN, 127.0.0.1 only): otherwise the administrator would
#       sign in on the PUBLIC address (KC_HOSTNAME), where the edge refuses
#       /auth/realms/master. Repeated while the password is set.
#     * MFA for everyone (GRAPHRAG_KEYCLOAK_MFA=required, the default): the realm
#       gets the "browser-mfa" flow - password, then an authenticator code, set
#       up at the first sign-in by whoever has none - bound as its browser flow.
#       Done ONCE per realm (marked by the realm attribute graphragMfaFlow): an
#       administrator who later binds another flow, or deletes this one, keeps
#       their choice across restarts. GRAPHRAG_KEYCLOAK_MFA=off skips it.
#     * No second sign-in to set up or delete an authenticator from the account
#       page (My security ▸ Manage my authenticator): Keycloak asks for one when
#       the last sign-in is older than 5 minutes; CONFIGURE_TOTP and
#       delete_credential accept GRAPHRAG_KEYCLOAK_AIA_MAX_AGE seconds instead
#       (default 43200 = the 12 h Graph-RAG session). Once per realm as well
#       (realm attribute graphragAiaMaxAge).
#    All of it is stored in Keycloak's database, so it survives restarts.
set -u

KCADM=/opt/keycloak/bin/kcadm.sh
REALM=graphrag
FLOW=browser-mfa
FORMS=browser-mfa-forms

# Adds an execution (authenticator) to a flow; prints nothing.
add_execution() { "$KCADM" create "authentication/flows/$1/executions/execution" -r "$REALM" --config "$cfg" -s "provider=$2" >/dev/null 2>&1; }

# Sets the requirement of every execution of $FLOW whose line (id,name,...) matches $1.
set_requirement() {
  local line id prio
  "$KCADM" get "authentication/flows/$FLOW/executions" -r "$REALM" --config "$cfg" \
    --format csv --noquotes --fields id,displayName,providerId,priority | grep -E "$1" | while IFS= read -r line; do
    id=$(echo "$line" | cut -d, -f1)
    prio=$(echo "$line" | cut -d, -f4)
    "$KCADM" update "authentication/flows/$FLOW/executions" -r "$REALM" --config "$cfg" \
      -b "{\"id\":\"$id\",\"requirement\":\"$2\",\"priority\":${prio:-0}}" >/dev/null
  done
}

install_mfa_flow() {
  # (the whole realm is read: "--fields attributes" leaves custom attributes out)
  if "$KCADM" get "realms/$REALM" --config "$cfg" 2>/dev/null | grep -q '"graphragMfaFlow"'; then
    return 0   # done before: the administrator's later choices win
  fi
  if ! "$KCADM" get "authentication/flows" -r "$REALM" --config "$cfg" --fields alias --format csv --noquotes | grep -qx "$FLOW"; then
    "$KCADM" create authentication/flows -r "$REALM" --config "$cfg" -s "alias=$FLOW" -s providerId=basic-flow \
      -s topLevel=true -s builtIn=false -s "description=Graph-RAG: password, then an authenticator code for everyone" >/dev/null 2>&1 || return 1
    add_execution "$FLOW" auth-cookie || return 1
    add_execution "$FLOW" identity-provider-redirector || return 1
    "$KCADM" create "authentication/flows/$FLOW/executions/flow" -r "$REALM" --config "$cfg" \
      -s "alias=$FORMS" -s type=basic-flow -s provider=registration-page-form \
      -s "description=Username, password and authenticator code" >/dev/null 2>&1 || return 1
    add_execution "$FORMS" auth-username-password-form || return 1
    add_execution "$FORMS" auth-otp-form || return 1
    set_requirement ',auth-cookie,|,identity-provider-redirector,|^[^,]*,'"$FORMS"',' ALTERNATIVE
    set_requirement ',auth-username-password-form,|,auth-otp-form,' REQUIRED
  fi
  "$KCADM" update "realms/$REALM" --config "$cfg" -s "browserFlow=$FLOW" -s 'attributes.graphragMfaFlow=installed' >/dev/null 2>&1
}

# Account page actions (set up / delete an authenticator) without a fresh sign-in
# for $1 seconds; once per realm.
set_aia_max_age() {
  local action
  if "$KCADM" get "realms/$REALM" --config "$cfg" 2>/dev/null | grep -q '"graphragAiaMaxAge"'; then
    return 0
  fi
  for action in CONFIGURE_TOTP delete_credential; do
    "$KCADM" update "authentication/required-actions/$action/config" -r "$REALM" --config "$cfg"       -b "{\"config\":{\"max_auth_age\":\"$1\"}}" >/dev/null 2>&1 || return 1
  done
  "$KCADM" update "realms/$REALM" --config "$cfg" -s "attributes.graphragAiaMaxAge=$1" >/dev/null 2>&1
}

if [ -z "${KC_BOOTSTRAP_ADMIN_PASSWORD:-}" ]; then
  unset KC_BOOTSTRAP_ADMIN_USERNAME KC_BOOTSTRAP_ADMIN_PASSWORD
else
  (
    cfg=/tmp/kcadm-graphrag.config
    for _ in $(seq 1 120); do
      "$KCADM" config credentials --config "$cfg" --server http://127.0.0.1:8080/auth \
        --realm master --user "$KC_BOOTSTRAP_ADMIN_USERNAME" --password "$KC_BOOTSTRAP_ADMIN_PASSWORD" >/dev/null 2>&1 && break
      sleep 5
    done
    if [ -n "${KC_HOSTNAME_ADMIN:-}" ]; then
      if "$KCADM" update realms/master --config "$cfg" -s "attributes.frontendUrl=${KC_HOSTNAME_ADMIN}" >/dev/null 2>&1; then
        echo "[graphrag] master realm sign-in kept on ${KC_HOSTNAME_ADMIN}"
      else
        echo "[graphrag] WARNING: could not set the master realm frontend URL to ${KC_HOSTNAME_ADMIN}" >&2
      fi
    fi
    case "${GRAPHRAG_KEYCLOAK_MFA:-required}" in
      off|false|no|0) echo "[graphrag] MFA flow not installed (GRAPHRAG_KEYCLOAK_MFA=off)" ;;
      *)
        if install_mfa_flow; then
          echo "[graphrag] realm $REALM: browser flow $FLOW (MFA for everyone) in place"
        else
          echo "[graphrag] WARNING: could not install the $FLOW flow in realm $REALM" >&2
        fi ;;
    esac
    if set_aia_max_age "${GRAPHRAG_KEYCLOAK_AIA_MAX_AGE:-43200}"; then
      echo "[graphrag] realm $REALM: authenticator set-up from the account page without a new sign-in (${GRAPHRAG_KEYCLOAK_AIA_MAX_AGE:-43200} s)"
    else
      echo "[graphrag] WARNING: could not set max_auth_age on realm $REALM" >&2
    fi
    rm -f "$cfg"
  ) &
fi

exec /opt/keycloak/bin/kc.sh "$@"
