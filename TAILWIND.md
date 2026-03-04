# Tailwind CSS Setup

This project uses Tailwind CSS for styling. The setup is designed to be easily modifiable.

## Quick Start

1. Install dependencies:
   ```bash
   npm install
   ```

2. Build CSS for production:
   ```bash
   npm run build:css
   ```

3. Watch for changes during development:
   ```bash
   npm run build:css:watch
   ```

   Or use foreman (runs both Rails and CSS watcher):
   ```bash
   ./bin/dev
   ```

## File Structure

- `tailwind.config.js` - Configuration for Tailwind (colors, fonts, etc.)
- `app/assets/stylesheets/application.css` - Main CSS file with custom styles
- `app/assets/builds/application.css` - Compiled CSS (auto-generated)

## Customization

### Colors
Edit `tailwind.config.js` to modify the color palette:
```javascript
colors: {
  primary: {
    500: '#3b82f6', // Change this to your brand color
    // ... other shades
  },
}
```

### Custom Components
Modify the `@layer components` section in `application.css`:
```css
@layer components {
  .btn {
    /* Your custom button styles */
  }
}
```

### Utility Classes
Add utilities in the `@layer utilities` section:
```css
@layer utilities {
  .text-shadow {
    text-shadow: 0 2px 4px rgba(0,0,0,0.1);
  }
}
```

## Available Classes

### Buttons
- `.btn` - Base button
- `.btn-primary` - Primary button (blue)
- `.btn-secondary` - Secondary button (white/gray)

### Cards
- `.card` - White card with shadow

### Forms
- `.form-input` - Styled input field
- `.form-label` - Styled label

### Navigation
- `.nav-link` - Navigation link
- `.nav-link-active` - Active navigation link

### Layout
- `.container-custom` - Max-width container with padding

## Learn More

- [Tailwind CSS Documentation](https://tailwindcss.com/docs)
- [Tailwind CSS Cheat Sheet](https://tailwindcomponents.com/cheatsheet/)
