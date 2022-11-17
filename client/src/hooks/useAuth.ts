import {
  createContext,
  ReactElement,
  useContext,
  useEffect,
  useMemo,
  useState,
} from "react";
import { getCurrentSession } from "../Authentication/AuthHelper";
import { KratosSession } from "../Authentication/AuthTypes";
import create from "zustand";

export interface AuthContextState {
  expires_at?: string;
  userId?: string;
  isSignedIn: boolean;
  logoutUrl?: string;
  __rawSession?: KratosSession;
}

let defaultState: AuthContextState = {
  expires_at: undefined,
  userId: undefined,
  isSignedIn: false,
  logoutUrl: undefined,
  __rawSession: undefined,
};

export type AuthContextType = [
  state: AuthContextState,
  setState: (val: KratosSession) => void
];

interface AuthStoreType {
    state: AuthContextState, 
    setRawState: (newState: AuthContextState) => void,
    setKratosSession: (session: KratosSession) => void,
}

const useAuthStore = create<AuthStoreType>((set) => ({
  state: defaultState,
  setRawState: (newState) => set({ state: newState }),
  setKratosSession: (session) => set({state: getStateFromSession(session)}),
}));

function getStateFromSession(session: KratosSession): AuthContextState {
  return {
    expires_at: session.expires_at,
    isSignedIn: session.active ?? false,
    userId: session.id,
    __rawSession: session,
  };
}

export function useAuthContext(skipCheckCurrentSession?: boolean): AuthContextType {
  const [authState, setSession] = useAuthStore((store) => [store.state, store.setKratosSession]);

  useEffect(() => {
    if (!skipCheckCurrentSession && !isSessionActive(authState)) {
      getCurrentSession(setSession, () => {
        console.log("No user is logged in");
      });
    }
  }, []);

  return [authState, setSession];
}

function isSessionActive(session: AuthContextState) {
  if (!session.expires_at || !session.isSignedIn) {
    return false;
  }

  if (Date.parse(session.expires_at) > Date.now()) {
    return false;
  }

  return true;
}
