import { useState } from 'react'
import { useAuthContext } from './hooks/useAuth';
import { Home } from './pages/home/Home';
import { PreLogin } from './pages/PreLogin';

function App() {
  const [session] = useAuthContext();

  if (!session.isSignedIn) {
    return <PreLogin/>
  }

  return <>
    <Home/>
  </>
}

export default App
