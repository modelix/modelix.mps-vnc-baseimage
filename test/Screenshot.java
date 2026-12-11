import java.awt.GraphicsEnvironment;
import java.awt.Rectangle;
import java.awt.Robot;
import java.io.File;
import javax.imageio.ImageIO;

/** Saves the content of the X display ($DISPLAY) as a PNG file. */
public class Screenshot {
    public static void main(String[] args) throws Exception {
        Rectangle bounds = GraphicsEnvironment.getLocalGraphicsEnvironment()
                .getDefaultScreenDevice().getDefaultConfiguration().getBounds();
        ImageIO.write(new Robot().createScreenCapture(bounds), "png", new File(args[0]));
    }
}
